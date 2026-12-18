// Retire expired payloads only after a successful, settled input. Resolve every retained edge before swapping worlds.
#include "runtime/world.hpp"
#include <algorithm>

namespace strata {
namespace {
using Cutoffs=std::map<Name,Position>;

Cutoffs expired(const World &w) {
    Cutoffs cuts;
    for (const auto &[name,id]:w.game->history.limits) {
        auto closing=w.occurrences.find(w.game->history.periods.at(id));
        auto records=w.occurrences.find(name);
        if (closing==w.occurrences.end() || records==w.occurrences.end()) continue;
        auto cutoff=closing->second.back();
        if (records->second.front()<=cutoff) cuts.emplace(name,cutoff);
    }
    return cuts;
}

bool retire(const Entry &row,Position pos,const Cutoffs &cuts) {
    if (row.kind!="fact") return false;
    auto found=cuts.find(row.name);
    return found!=cuts.end() && pos<=found->second;
}

// Causal parents remain addressable even if no current field names them. Published handles may also live in a host.
std::vector<bool> required_edges(const World &w,Position first) {
    std::vector<bool> needed(w.journal.size()+1);
    for (Position pos=first;pos<=w.journal.size();++pos) {
        const auto &row=w.entry(pos);
        needed[row.parent]=needed[row.reference]=true;
    }
    return needed;
}

void transfer(const World &w,World &next,const Cutoffs &cuts) {
    const Position first=next.journal.size()+1;
    auto needed=required_edges(w,first);
    const auto &plan=w.game->history;
    std::vector<Position> positions(w.journal.size()-first+1);
    auto remap=[&](Position pos) { return pos<first ? pos : positions.at(pos-first); };
    const auto &seen=w.cursors.read();
    next.cursors={};
    const auto start=w.entry(first).serial;
    for (auto serial:seen) if (serial<start) next.cursors.edit().push_back(serial);
    for (Position pos=first;pos<=w.journal.size();++pos) {
        const auto &old=w.entry(pos);
        const bool discard=retire(old,pos,cuts);
        const bool cursor=old.kind=="fact" && std::binary_search(seen.begin(),seen.end(),old.serial);
        if (discard && !needed[pos] && !plan.addressed.count(old.name) && !cursor) continue;
        if (cursor && !discard) next.cursors.edit().push_back(old.serial);
        Draft row=discard ? Draft{old.revision,old.parent,old.actor,"identity",old.name} : detach(old);
        row.serial=old.serial;
        row.parent=remap(row.parent);
        row.reference=remap(row.reference);
        next.journal.push_back(std::move(row));
        positions[pos-first]=next.journal.size();
        next.index(next.journal.size());
    }
    for (auto &work:next.queue.edit()) work.origin=remap(work.origin);
    next.reindex_work();
}
}

// The scratch world only owns history. It never rebuilds the live board or touches its undo records.
World::World(const World &w,Position prefix)
    : State(w),HistoryStore(w),game(w.game),lists(w.lists) {
    truncate(prefix);
}

void World::commit_input(const Input &input,Position prefix) {
    const auto &policy=game->history;
    if (!policy.limits.empty() && suspended.read().empty()) {
        auto cuts=expired(*this);
        if (!cuts.empty()) {
            Position first=journal.size();
            for (const auto &cut:cuts) first=std::min(first,occurrences.at(cut.first).front());
            World next(*this,first-1);
            transfer(*this,next,cuts);
            retain_input(input,prefix);
            static_cast<HistoryStore &>(*this)=std::move(static_cast<HistoryStore &>(next));
            cursors=std::move(next.cursors);
            queue=std::move(next.queue);
            return;
        }
    }
    retain_input(input,prefix);
}
}
