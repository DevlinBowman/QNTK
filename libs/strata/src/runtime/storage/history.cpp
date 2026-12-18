// Maintain journal indexes on publication, rollback and restore. Look up the relevant lifetime or
// field change without walking unrelated events, with every write in a batch visible at its start.
#include "runtime/world.hpp"
#include "runtime/storage/history/positions.hpp"
#include <algorithm>
#include <unordered_set>

namespace strata {
Number World::history_by(const Instruction &i, Number value, Number ordinal) const {
    const bool count = i.op == Op::count_by;
    if (!count) check(ordinal >= 0, "invalid history index");
    const Position since = count ? position(ordinal) : 0;
    const auto &buckets = keyed.at(i.name).at(i.slot);
    auto found = buckets.find(value);
    if (found == buckets.end()) return 0;
    const auto &rows = found->second;
    if (count) return Number(rows.end() - std::upper_bound(rows.begin(),rows.end(),since));
    if (!ordinal || size_t(ordinal) > rows.size()) return 0;
    return event(rows[rows.size() - ordinal]);
}

// A simultaneous write takes effect at its batch boundary in every history query.
static auto after(const World &world, const std::vector<Position> &rows, Position since) {
    return std::upper_bound(rows.begin(),rows.end(),since,[&](Position at, Position row) {
        auto batch = world.entry(row).reference;
        return at < (batch ? batch : row);
    });
}

// Return affected live identities in first-change order. Bound the search by
// the caller's event, leaving old transactions and unrelated fields untouched.
Number World::changed(const Name &field, Position since) {
    auto it = changes.find(field);
    if (it == changes.end()) return 0;
    const auto &rows = it->second;
    std::unordered_set<Number> seen;
    Args result;
    for (auto row = after(*this,rows,since); row != rows.end(); ++row) {
        const auto id = entry(*row).subject;
        if (seen.insert(id).second && live.count(id)) result.push_back(id);
    }
    return list(std::move(result));
}

// Compare membership at the two boundaries. An identity created and removed
// inside the interval belongs to neither result. Match the order of entities().
Number World::lifecycle_since(Op op, Position since) {
    const auto &rows = lifetimes.chronological;
    Args result;
    for (auto it = std::upper_bound(rows.begin(),rows.end(),since); it != rows.end(); ++it) {
        const auto &row = entry(*it);
        if (op == Op::created_since) {
            if (row.kind == "create" && live.count(row.subject)) result.push_back(row.subject);
        } else if (row.kind == "remove" && exists(since,row.subject)) {
            result.push_back(row.subject);
        }
    }
    // Creation allocates increasing identities. Removal may occur in any order.
    if (op == Op::retired_since) std::sort(result.begin(),result.end());
    return list(std::move(result));
}

bool World::indexes_field(const Name &field) const {
    return game->history.indexes(field) || writes.count(field);
}

void World::index(Position pos) {
    const auto &e = entry(pos);
    if (e.reference || (game->observe_queue && e.kind == "enqueue")) index_work(e,pos);
    if (e.kind == "unavailable" || e.kind == "veto") {
        if (const auto work = resolving_work(e.reference)) work_issues[work].push_back(pos);
    }
    if (e.kind == "finish" && !entry(e.parent).member.empty()) completions.emplace(e.parent,pos);
    if (e.kind == "finish" || e.kind == "fact") {
        occurrences[e.name].push_back(pos);
        // Finish -> invocation -> direct caller. Intervening rules have their own parents.
        if (auto it = results.find(e.name); it != results.end()) {
            auto owner = caller(entry(e.parent).parent);
            if (owner && entry(owner).kind == "begin") it->second[owner].push_back(pos);
        }
        auto found = keyed.find(e.name);
        if (found != keyed.end())
            for (auto &[slot,buckets] : found->second) buckets[e.args.at(slot)].push_back(pos);
    } else if (e.kind == "write") {
        if (e.before==e.after) return;
        if (indexes_field(e.name)) writes[e.name][e.subject].push_back(pos);
        if (game->history.changed_fields.count(e.name) &&
            (game->field(e.name).type != Type::list || items(e.before) != items(e.after)))
            changes[e.name].push_back(pos);
    } else if (e.kind == "create" || e.kind == "remove") {
        lifetimes.by_subject[e.subject].push_back(pos);
        if (game->history.lifecycle_changes) lifetimes.chronological.push_back(pos);
    }
}

void World::truncate(size_t size) noexcept {
    while (journal.size() > size) {
        const auto &e = entry(journal.size());
        if (e.reference || (game->observe_queue && e.kind == "enqueue")) unindex_work(e);
        if (e.kind == "unavailable" || e.kind == "veto")
            pop_position(work_issues,resolving_work(e.reference),journal.size());
        if (e.kind == "finish" && !completions.empty()) completions.erase(e.parent);
        if (e.kind == "finish" || e.kind == "fact") {
            pop_position(occurrences,e.name,journal.size());
            if (auto it = results.find(e.name); it != results.end())
                pop_position(it->second,caller(entry(e.parent).parent),journal.size());
            auto found = keyed.find(e.name);
            if (found != keyed.end())
                for (auto &[slot,buckets] : found->second) pop_position(buckets,e.args[slot],journal.size());
        } else if (e.kind == "create" || e.kind == "remove") {
            pop_position(lifetimes.by_subject,e.subject,journal.size());
            auto &rows = lifetimes.chronological;
            if (!rows.empty() && rows.back() == journal.size()) rows.pop_back();
        } else if (e.kind == "write") {
            pop_position(changes,e.name,journal.size());
            auto it = writes.find(e.name);
            if (it != writes.end()) pop_position(it->second,e.subject,journal.size());
        }
        journal.pop_back();
    }
}

bool World::exists(Position at, Number id) const {
    check(at <= journal.size(), "unknown position");
    if (at == journal.size()) return live.count(id);
    auto it = lifetimes.by_subject.find(id);
    if (it != lifetimes.by_subject.end()) {
        const auto &events = it->second;
        auto end = std::upper_bound(events.begin(),events.end(),at);
        if (end != events.begin()) return entry(*std::prev(end)).kind == "create";
    }
    return game->entities.count(id);
}

// A trusted projection can ask a question the compiled programs never ask. Backfill one
// branch-local field on first historical use. Future writes and rollback use the same index.
static World::HistoryBuckets backfill(const World &world,const Name &field) {
    World::HistoryBuckets rows;
    for (Position pos=1;pos<=world.journal.size();++pos) {
        const auto &e=world.entry(pos);
        if (e.kind=="write" && e.name==field && e.before!=e.after) rows[e.subject].push_back(pos);
    }
    return rows;
}

Number World::at(Position position, Number id, const Name &field) {
    check(exists(position,id), "entity absent at position");
    if (position < journal.size()) {
        auto index=writes.find(field);
        if (index==writes.end() && !game->history.indexes(field)) {
            game->field(field);
            index=writes.emplace(field,backfill(*this,field)).first;
        }
        if (index!=writes.end()) {
            const auto &subjects=index->second;
            if (auto it=subjects.find(id);it!=subjects.end()) {
                auto later=after(*this,it->second,position);
                if (later!=it->second.end()) return entry(*later).before;
            }
        }
    }
    auto current = state.find({id,field});
    return current == state.end() ? game->field(field).initial : current->second;
}
}
