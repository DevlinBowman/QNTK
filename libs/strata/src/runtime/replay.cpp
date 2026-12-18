// Rebuild accepted inputs on a separate branch. Only publish a takeback after every surviving input succeeds.
#include "runtime/world.hpp"
#include <algorithm>

namespace strata {
// A surviving input can only name identities and collection handles from the common prefix.
static void validate_survivor(const Game &game, const Input &input, Number allocated, size_t lists) {
    check(!input.answer, "cannot rebind dependent answer");
    check(input.actor <= allocated, "cannot rebind actor");
    const auto &params = game.definition(input.name).signature.params;
    for (size_t i = 0; i < params.size(); ++i) {
        auto t = params[i].type;
        if (t == Type::reference || t == Type::optional_reference || t == Type::identity)
            check(input.args.at(i) <= allocated, "cannot rebind identity");
        if (t == Type::list)
            check(size_t(input.args.at(i)) < lists, "cannot rebind collection");
    }
}

// Keep discarded event handles unavailable even if an omitted-input branch is itself replayed.
static void reserve(World &copy, Number floor) {
    copy.watermark = std::max(copy.watermark, floor);
    copy.reservations[copy.revision] = copy.watermark;
}

World replay(const World &world, Position omit) {
    check(world.game->history.keeps_inputs(), "replay requires input retention");
    check(omit <= world.inputs.size(), "unknown input");
    World copy(world.game);
    Number allocated = 0;
    size_t lists = 0;
    for (size_t index = 0; index <= world.inputs.size(); ++index) {
        auto reservation = world.reservations.find(index);
        if (reservation != world.reservations.end()) reserve(copy,reservation->second);
        if (index == world.inputs.size()) break;
        if (index + 1 == omit) {
            allocated = copy.allocated;
            lists = copy.lists.size();
            reserve(copy,world.watermark);
            continue;
        }
        const auto &input = world.inputs[index];
        if (omit && index >= omit) validate_survivor(*copy.game, input, allocated, lists);
        submit(copy, copy.revision, input);
    }
    return copy;
}

// A gesture with no reversible predecessor continues as ordinary play.
// An explicit undo request instead returns a stable rejection.
void Runtime::refuse_takeback(Frame &f,const Instruction &i) {
    if (!i.value) blocked={ST_BLOCKED,0,f.definition->signature.name.c_str(),"outside takeback scope",nullptr,0,0};
}

// Only a previously settled root command can be canceled. The tentative inverse itself publishes no gameplay.
void Runtime::retract(Frame &f, const Instruction &i) {
    check(execution.frames.size() == 1 && world.entry(f.anchor).revision == world.revision,
          "retraction requires fresh input");
    Retraction undo{};
    if (!i.member.empty()) {
        undo.scope=&world.game->takebacks.at(i.member);
        undo.subjects.assign(f.stack.end()-i.slot,f.stack.end());
        f.stack.resize(f.stack.size()-i.slot);
    }
    const auto pos=world.position(take(f.stack));
    if (undo.scope && (!pos || world.last(i.name)!=pos)) return refuse_takeback(f,i);
    const auto &prior = world.entry(pos);
    check(prior.kind == "finish" && prior.name == i.name && prior.revision < world.revision,
          "expected prior command");
    const auto &root = world.entry(prior.parent);
    if (undo.scope && (root.parent || root.revision!=prior.revision ||
        !confined(world,prior.parent,undo,actor,f.anchor))) return refuse_takeback(f,i);
    check(root.kind == "begin" && !root.parent && root.revision == prior.revision,
          "cannot retract nested or resumed command");
    undo.revision=prior.revision;
    throw undo;
}

using Cancellations = std::map<Position, Position>;
static Cancellations cancellations(const World &world, Position removed) {
    Cancellations result;
    for (Position pos=1; pos<=world.journal.size(); ++pos) {
        const auto &row=world.entry(pos);
        if (row.revision >= removed)
            check(row.kind != "create" && row.kind != "request", "cannot retract across identity or choice");
        if (row.kind == "retract") result[row.revision] = world.entry(row.reference).revision;
    }
    result[world.revision+1] = removed;
    return result;
}

static Position marker(World &w, const Input &input, Position reference) {
    w.inputs.push_back(input);
    return w.append({++w.revision,0,input.actor,reference ? "retract" : "retracted",
                     input.name,{},0,0,0,input.args,reference});
}

// The source may have already retired earlier payloads. Revision starts survive every permitted cut.
static Number before_input(const World &world, Position revision) {
    Position low=1,high=world.journal.size()+1;
    while (low<high) {
        auto mid=low+(high-low)/2;
        if (world.entry(mid).revision<revision) low=mid+1;
        else high=mid;
    }
    const auto &row=world.entry(low);
    check(row.revision==revision,"missing input boundary");
    return row.serial-1;
}

static World rebuild(const World &world, const Input &inverse, const Retraction &undo) {
    const auto removed=undo.revision;
    Position first=0;
    auto adjustments = cancellations(world,removed);
    std::map<Position,Position> canceled;
    for (const auto &[action, target] : adjustments) canceled[target] = 0;
    World copy(world.game);
    Number allocated = 0;
    size_t lists = 0;
    copy.reservations = world.reservations;
    for (Position rev = 1; rev <= world.revision; ++rev) {
        // Earlier takebacks may already have left gaps. Preserve the exact prefix,
        // then allocate a fresh suffix, so stale inputs fail normal argument validation.
        if (rev < removed) copy.watermark = world.game->history.limits.empty()
            ? world.entry(copy.journal.size()+1).serial-1 : before_input(world,rev);
        const auto &input = world.inputs.at(rev-1);
        if (rev == removed) {
            first=copy.journal.size()+1;
            copy.watermark = world.watermark;
            allocated = copy.allocated;
            lists = copy.lists.size();
        }
        if (canceled.count(rev)) canceled[rev] = marker(copy,input,0);
        else if (adjustments.count(rev)) marker(copy,input,canceled.at(adjustments.at(rev)));
        else {
            if (rev > removed) validate_survivor(*copy.game,input,allocated,lists);
            try { apply_input(copy,copy.revision,input); }
            catch (const Retraction &) { throw std::invalid_argument("dependent retraction"); }
        }
    }
    if (undo.scope && (!confined(copy,first,undo,inverse.actor) ||
                       !preserves_survivors(world,copy,first,undo))) {
        const auto &name=world.game->definition(inverse.name).signature.name;
        throw Rejection({ST_BLOCKED,0,name.c_str(),"outside takeback scope",nullptr,0,0});
    }
    check(copy.suspended.read().empty() && copy.allocated == world.allocated, "incompatible replay");
    marker(copy,inverse,canceled.at(removed));
    return copy;
}

Number submit(World &world, Position expected, const Input &input, Report report) {
    if (report.out) *report.out = {};
    try { return apply_input(world,expected,input,report); }
    catch (const Retraction &undo) {
        // Omitting the last command has no survivors to revalidate. The command
        // began without a suspension. Only the affected suffix can bar retraction.
        if (report.preview && undo.revision == world.revision && world.reservations.empty()) {
            for (auto pos=world.journal.size(); pos && world.entry(pos).revision==undo.revision; --pos) {
                const auto &row=world.entry(pos);
                check(row.kind!="create" && row.kind!="request", "cannot retract across identity or choice");
            }
            check(world.watermark <= INT32_MAX-2, "event identity limit");
        } else {
            auto branch = rebuild(world,input,undo);
            if (!report.preview) world = std::move(branch);
        }
        if (report.out) {
            report.out->status = ST_ALLOWED;
            report.out->takeback = 1;
        }
        return 0;
    }
}
}
