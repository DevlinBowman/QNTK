// Follow a queue identity after removal. Rebuild the same transition index
// from the journal on restore and undo individual entries on rollback.
#include "runtime/world.hpp"
#include "runtime/storage/history/positions.hpp"
#include <algorithm>

namespace strata {
using Slot = Position World::Progress::*;
static Slot slot(const Name &kind) {
    if (kind == "resolve" || kind == "withdraw" || kind == "cancel") return &World::Progress::transition;
    if (kind == "disposition") return &World::Progress::decision;
    if (kind == "settled") return &World::Progress::completion;
    return nullptr;
}

void World::index_work(const Entry &row, Position pos) {
    if (row.kind == "handoff") handoffs[row.reference].push_back(pos);
    const auto field = slot(row.kind);
    if (game->observe_removals && field == &Progress::transition) queue_removals.push_back(pos);
    if (game->observe_queue && (field == &Progress::transition || row.opens_work() ||
        row.kind == "handoff" || row.kind == "link" ||
        row.kind == "rewrite" || row.kind == "retarget")) queue_edits.push_back(pos);
    if (field) {
        auto &state = progress[row.reference];
        check(!(state.*field),"duplicate work transition");
        state.*field = pos;
    }
}

void World::unindex_work(const Entry &row) noexcept {
    if (row.kind == "handoff") pop_position(handoffs,row.reference,journal.size());
    if (!queue_removals.empty() && queue_removals.back() == journal.size()) queue_removals.pop_back();
    if (!queue_edits.empty() && queue_edits.back() == journal.size()) queue_edits.pop_back();
    if (auto field = slot(row.kind)) {
        auto found = progress.find(row.reference);
        if (found == progress.end() || found->second.*field != journal.size()) return;
        if (field == &Progress::transition) progress.erase(found);
        else found->second.*field = 0;
    }
}

// The opening row already holds the controller, including for a new copy.
// Allocate history only for occurrences whose authority actually changed.
st_work_control_info World::work_control(Number work, Number through) const {
    const Position origin = work_origin(work);
    const Position end = through ? position(through) : journal.size();
    check(end >= origin,"control lookup precedes work");
    const auto initial = entry(origin).after;
    const auto found = handoffs.find(origin);
    if (found == handoffs.end()) return {initial,initial,0,0};
    const auto &rows = found->second;
    const auto next = rows.back() <= end ? rows.end() : std::upper_bound(rows.begin(),rows.end(),end);
    if (next == rows.begin()) return {initial,initial,0,0};
    const auto change = *(next-1);
    return {initial,entry(change).args.at(1),event(change),uint32_t(next-rows.begin())};
}

static Position paused(const World &world, Position transition) {
    for (const auto &execution : world.suspended.read()) {
        for (const auto &frame : execution.frames) {
            const auto &anchor = world.entry(frame.anchor);
            auto parent = anchor.kind == "finish" ? world.entry(anchor.parent).parent : anchor.parent;
            if (parent == transition) return execution.request.id;
        }
    }
    return 0;
}

Position World::work_origin(Number work) const {
    const auto origin = position(work);
    const auto &start = entry(origin);
    check(start.opens_work(),"expected a work event");
    return origin;
}

// Pending positions follow removals below the entry. Once it leaves, its
// transition owns the last position even if nested work changes the queue.
Number World::work_position(Number work) const {
    const auto found = progress.find(work_origin(work));
    if (found != progress.end()) return entry(found->second.transition).before;
    const auto index = locate_work(work);
    check(index < queue.read().size() && index < INT32_MAX,"invalid pending work position");
    return Number(index+1);
}

st_work_progress World::work_state(Number work) const {
    const auto origin = work_origin(work);
    auto found = progress.find(origin);
    if (found == progress.end()) {
        const auto &waits = suspended.read();
        for (auto it = waits.rbegin(); it != waits.rend(); ++it) {
            const auto id = it->request.id;
            if (entry(id).reference == origin) return {"pending",0,0,0,event(id)};
        }
        return {"pending",0,0,0,0};
    }
    const auto &state = found->second;
    const auto &move = entry(state.transition);
    const auto transition = event(state.transition);
    if (move.kind != "resolve") {
        auto status = move.kind == "withdraw" ? "withdrawn" : "cancelled";
        if (!move.member.empty()) status = move.member.c_str();
        return {status,transition,0,transition,0};
    }
    const auto decision = event(state.decision);
    if (state.completion) {
        const auto &outcome = entry(state.completion);
        return {outcome.member.c_str(),transition,decision,event(state.completion),0};
    }
    const auto request = paused(*this,state.transition);
    return {request ? "suspended" : "resolving",transition,decision,0,event(request)};
}

// A procedure can distinguish a failed effect or invalidated intent from its
// own successful return. Only the direct resolution owns that work identity.
void Runtime::disposition(Frame &frame, const Instruction &i) {
    auto parent = world.entry(frame.anchor).parent;
    if (!parent || world.entry(parent).kind != "resolve") return;
    auto origin = world.entry(parent).reference;
    world.append({world.revision,frame.anchor,actor,"disposition",frame.name,i.name,0,0,0,{},origin});
}

void Runtime::complete_work(Position begin, Position result, const char *status) {
    const auto &opening = world.entry(begin);
    if (!opening.parent) return;
    const auto &dispatch = world.entry(opening.parent);
    if (dispatch.kind != "resolve") return;
    const auto decision = world.progress.at(dispatch.reference).decision;
    const Name outcome = decision ? world.entry(decision).member : status;
    world.append({world.revision,result,actor,"settled",opening.name,outcome,0,0,0,{},dispatch.reference});
}
}
