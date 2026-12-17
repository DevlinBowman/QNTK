// Trace only allocations since the outermost command began. Every durable field mutation, argument,
// result, request and work edit has journal evidence. A suspension keeps the entire scratch suffix alive.
#include "runtime/world.hpp"
#include <algorithm>

namespace strata {
// After-rules switch the root anchor to a completion, possibly in a later input.
Position World::collection_prefix() const {
    if (suspended.read().empty()) return journal.size();
    const auto anchor=suspended.read().front().frames.front().anchor;
    const auto &row=entry(anchor);
    return (row.kind=="finish" ? row.parent : anchor)-1;
}

// Visit only typed handles. Choices and work arguments are recorded when published or edited.
// Internal grouping descriptors never escape a frame and stay in scratch throughout suspension.
template<class Visit> static void references(const Game &game,const Entry &e,Visit visit) {
    auto pair=[&](Type type) {
        if (collection_type(type)) {
            visit(e.before);
            visit(e.after);
        }
    };
    if (e.kind=="write") return pair(game.field(e.name).type);
    if (e.kind=="request") return visit(e.args.at(3));
    if (e.kind=="amend" || e.kind=="retarget") {
        const auto &signature=game.definition(e.name).signature;
        return pair(signature.params.at(signature.slot(e.member)).type);
    }
    if (e.args.empty() && e.kind!="finish") return;
    // Declines carry no values. Published-only histories omit recall rows.
    if (e.kind=="answer" || e.kind=="transfer" || e.kind=="handoff" || e.kind=="sample") return;
    const auto &signature=game.definition(e.name).signature;
    if (e.kind=="finish" && collection_type(signature.output)) visit(e.after);
    for (size_t i=0;i<e.args.size();++i)
        if (collection_type(signature.params.at(i).type)) visit(e.args[i]);
}

static std::vector<bool> published(const World &w,Position prefix) {
    const auto start=w.lists.settled();
    std::vector<bool> keep(w.lists.size()-start);
    auto mark=[&](Number value) {
        if (size_t(value)>=start) keep.at(size_t(value)-start)=true;
    };
    // Skip signature lookups when no operand can name a new slot.
    auto candidate=[&](Number n) { return n>=0 && size_t(n)>=start && size_t(n)<w.lists.size(); };
    for (Position pos=prefix+1;pos<=w.journal.size();++pos) {
        const auto &e=w.entry(pos);
        if (candidate(e.before) || candidate(e.after) || std::any_of(e.args.begin(),e.args.end(),candidate))
            references(*w.game,e,mark);
    }
    return keep;
}

void World::validate_collections() const {
    if (!game->history.published_only) return;
    for (Position pos=1;pos<=journal.size();++pos)
        references(*game,entry(pos),[&](Number value){ items(value); });
}

void World::retain_input(const Input &input, Position prefix) {
    const auto &plan=game->history;
    if (plan.keeps_inputs()) inputs.push_back(input);
    try {
        if ((!plan.published_only || suspended.read().empty()) && lists.size()>lists.settled()) {
            if (plan.published_only) lists.settle(published(*this,prefix));
            else lists.settle({});
        }
    } catch (...) {
        if (plan.keeps_inputs()) inputs.pop_back();
        throw;
    }
}
}
