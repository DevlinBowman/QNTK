// Record state deltas and resolve named evidence through the journal indexes.
#include "runtime/world.hpp"
#include <algorithm>

namespace strata {
Number World::read(Number id, const Name &field) const {
    validate(Type::reference, id);
    auto it = state.find({id, field});
    return it == state.end() ? game->field(field).initial : it->second;
}

const Entry &World::entry(Position pos) const {
    check(pos && pos <= journal.size(), "unknown position");
    return journal[pos - 1];
}

Position World::last(const Name &name) const {
    auto it = occurrences.find(name);
    check(it != occurrences.end(), "no history for " + name);
    return it->second.back();
}

void World::reserve_event() {
    check(watermark < INT32_MAX, "event identity limit");
    ++watermark;
}

// A cursor can escape into a field. Materialize an ordering point only when one is actually requested.
Number World::cursor(Position parent,Number actor) {
    // Commands and cursor-reading queries retain their opening. Restored frames require an anchor.
    if (entry(journal.size()).serial!=watermark) {
        Draft point{revision,parent,actor,"identity",{}};
        point.serial=watermark;
        journal.push_back(std::move(point));
    }
    if (!game->history.limits.empty()) {
        const auto &row=entry(journal.size());
        if (row.kind=="fact" && game->history.limits.count(row.name) &&
            (cursors.read().empty() || cursors.read().back()!=row.serial))
            cursors.edit().push_back(row.serial);
    }
    return event(journal.size());
}

Position World::append(Draft entry) {
    reserve_event();
    if (game->history.compact() && entry.kind=="recall") return 0;
    entry.serial = watermark;
    if (!game->history.updates.empty() && (entry.kind=="fact" || entry.kind=="finish"))
        observe(entry.name,entry.args);
    journal.push_back(std::move(entry));
    index(journal.size());
    return journal.size();
}

Position Runtime::record(Position parent, Name kind, Name name, const Args &args, Number result) {
    Draft entry{world.revision, parent, actor, std::move(kind), std::move(name)};
    entry.args = args;
    entry.after = result;
    return world.append(std::move(entry));
}

Number Runtime::recall(Position parent, const Instruction &i, Number id) {
    const auto position = world.last(i.name);
    const auto &prior = world.entry(position);
    Number value;
    if (i.op == Op::historical) value = world.at(position, id, i.member);
    else value = i.slot == prior.args.size() ? prior.after : prior.args.at(i.slot);
    Draft read{world.revision, parent, actor, "recall", i.name, i.member, id, 0, value};
    read.reference = position;
    world.append(std::move(read));
    return value;
}

void Runtime::write(Position parent, Number id, const Name &field, Number value) {
    world.validate(world.game->field(field).type, value);
    if (batching) {
        if (!batch.emplace(Address{id,field},value).second) {
            auto &d = diagnostics.add("constraint","batch.duplicate","write","conflicting batch writes");
            d.batch = 1;
            d.subject = id;
            label(d.proposed,field.c_str());
            throw std::invalid_argument(d.message);
        }
        return;
    }
    const auto before = world.read(id, field);
    if (!world.game->memberships.empty()) edits.detach(world,id,field,before,value);
    apply_write(parent,id,field,before,value);
    if (!world.game->requirements.empty()) edits.validate_locations(world);
}

void Runtime::apply_write(Position parent, Number id, const Name &field, Number before, Number value) {
    if (!world.game->memberships.empty()) edits.attach(world,id,field,before,value);
    edits.assign(world,id,field,before,value);
    world.append({world.revision, parent, actor, "write", field, {}, id, before, value});
}

void Runtime::amend(Frame &frame, const Instruction &i, Number value) {
    auto &arg = frame.args.at(i.slot);
    world.append({world.revision, frame.parent, actor, "amend", frame.name,
                  i.name, 0, arg, value});
    arg = value;
}
}

namespace strata {
// Re-enter through normal validation and current rules. The old completion is evidence, never a state patch.
void Runtime::repeat(Frame &f, const Instruction &i) {
    auto pos = world.position(take(f.stack));
    const auto &prior = world.entry(pos);
    check(prior.name == i.name && prior.kind == "finish", "wrong completion");
    auto cause = record(f.parent, "repeat", i.name, prior.args);
    world.journal.back().reference = pos;
    enter(i.name, prior.args, cause, true);
}

static Number ancestor(const World &world, Position pos, const Name &name) {
    for (auto parent = world.entry(pos).parent; parent; parent = world.entry(parent).parent) {
        const auto &row = world.entry(parent);
        if (row.name == name && (row.kind == "begin" || row.kind == "fact")) {
            return world.event(parent);
        }
    }
    return 0;
}

// All name-only lookups share the same ordered occurrence positions.
static Number occurrence(const World &world, const Instruction &i, Position key) {
    auto it = world.occurrences.find(i.name);
    if (it == world.occurrences.end()) return 0;
    const auto &rows = it->second;
    if (i.op == Op::history)
        return key && key <= rows.size() ? world.event(rows[rows.size()-key]) : 0;
    const auto end = std::upper_bound(rows.begin(),rows.end(),key);
    if (i.op == Op::history_through) return end == rows.begin() ? 0 : world.event(*std::prev(end));
    check(rows.size() <= INT32_MAX, "event count overflow");
    return Number(rows.end()-end);
}

Number Runtime::evidence(Frame &f, const Instruction &i) {
    if (i.op == Op::seen) return world.occurrences.count(i.name) != 0;
    if (i.op == Op::last) return recall(f.parent,i,0);
    if (i.op == Op::historical) return recall(f.parent,i,take(f.stack));
    Number subject = (i.op == Op::at_position || i.op == Op::existed) ? take(f.stack) : 0;
    const auto operand = take(f.stack);
    if (i.op == Op::history_by || i.op == Op::count_by) return world.history_by(i,take(f.stack),operand);
    if (i.op == Op::history) check(operand >= 0, "invalid history index");
    const Position key = i.op == Op::history ? Position(operand) : world.position(operand);
    if (i.op == Op::existed) return world.exists(key,subject);
    if (i.op == Op::events_by) {
        const auto since = world.position(take(f.stack));
        return world.list(world.window_by(i.name, i.slot, take(f.stack), since, key));
    }
    if (i.op == Op::history_through || i.op == Op::history || i.op == Op::event_count)
        return occurrence(world,i,key);
    if (i.op == Op::changed) return world.changed(i.name,key);
    if (i.op == Op::created_since || i.op == Op::retired_since) return world.lifecycle_since(i.op,key);
    if (i.op == Op::is_event) {
        if (!key) return false;
        const auto &entry = world.entry(key);
        return entry.name == i.name && (entry.kind == "fact" || entry.kind == "finish");
    }
    Number value;
    if (i.op == Op::at_position) value = world.at(key, subject, i.name);
    else if (i.op == Op::ancestor) value = ancestor(world,key,i.name);
    else {
        const auto &e = world.entry(key);
        check(e.name == i.name, "wrong evidence");
        if (i.op == Op::event_result) {
            check(e.kind == "finish", "wrong completion");
            value = e.after;
        } else {
            check(e.kind == "fact" || e.kind == "finish" || e.kind == "begin", "wrong evidence");
            value = e.args.at(i.slot);
        }
    }
    world.append({world.revision, f.parent, actor, "recall", i.name, i.member, subject, 0, value, {}, Position(key)});
    return value;
}
}
