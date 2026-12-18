// Freeze an indexed interval of published occurrences. Distinguish execution ancestry from incidental evidence reads.
#include "runtime/world.hpp"
#include <algorithm>
#include <unordered_set>

namespace strata {
// Negative public handles cannot be confused with positive journal coordinates at the host boundary.
Number World::event(Position pos) const {
    return pos ? -entry(pos).serial : 0;
}

Position World::position(Number handle) const {
    if (!handle) return 0;
    check(handle < 0 && handle != INT32_MIN, "invalid event handle");
    size_t low = 0, high = journal.size();
    while (low < high) {
        const size_t middle = low + (high-low)/2;
        if (journal[middle].serial < -handle) low = middle+1;
        else high = middle;
    }
    check(low < journal.size() && journal[low].serial == -handle, "stale event handle");
    return low+1;
}

static Args interval(const World &world, const World::Positions &index, Position since, Position through) {
    auto first = std::upper_bound(index.begin(), index.end(), since);
    auto last = std::upper_bound(first, index.end(), through);
    check(last - first <= 65536, "event window too large");
    Args handles;
    handles.reserve(last-first);
    for (auto it = first; it != last; ++it) handles.push_back(world.event(*it));
    return handles;
}

Args World::window(const Name &name, Position since, Position through, bool direct) const {
    if (direct) {
        const auto &caller = entry(since);
        if (caller.kind == "finish") since = caller.parent;
        else check(caller.kind == "begin", "expected caller event");
        check(since <= through, "invalid event window");
        const auto &buckets = results.at(name);
        auto found = buckets.find(since);
        if (found == buckets.end()) return {};
        return interval(*this,found->second,since,through);
    }
    check(since <= through, "invalid event window");
    auto found = occurrences.find(name);
    if (found == occurrences.end()) return {};
    return interval(*this,found->second,since,through);
}

// A target and a journal interval identify one contiguous slice of an
// argument index. No unrelated occurrence needs to be materialized.
Args World::window_by(const Name &name, size_t slot, Number value, Position since, Position through) const {
    check(since <= through, "invalid event window");
    const auto &buckets = keyed.at(name).at(slot);
    const auto found = buckets.find(value);
    if (found == buckets.end()) return {};
    return interval(*this, found->second, since, through);
}

// Freeze the exact action's published facts in journal order. Filter in place
// before allocating a list so a batch never retains the intermediate prefixes.
Args World::outcomes(const Name &name, Position completion, size_t key) const {
    check(completion && entry(completion).kind == "finish", "expected a completed action");
    const auto root = entry(completion).parent;
    check(root && entry(root).kind == "begin" && entry(root).member == "action", "expected an action scope");
    const auto owner = event(root);
    auto matches = window(name,root,completion);
    std::unordered_set<Number> seen;
    matches.erase(std::remove_if(matches.begin(), matches.end(), [&](Number handle) {
        const auto pos = position(handle);
        if (context(pos).action != owner) return true;
        return key && !seen.insert(entry(pos).args.at(key-1)).second;
    }), matches.end());
    return matches;
}

void Runtime::events(Frame &f, const Instruction &i) {
    if (i.op == Op::events || i.op == Op::results) {
        auto through = world.position(take(f.stack));
        auto positions = world.window(i.name,world.position(take(f.stack)),through,i.op == Op::results);
        if (positions.empty()) {
            f.pc = i.slot;
            return;
        }
        // The existing resumable loop owns its snapshot. Positions are never exposed as entity handles.
        store_local(f.locals,i.value,positions.front());
        f.loops.push_back({0,0,i.value,std::move(positions)});
        return;
    }
    check(!f.loops.empty(), "missing event iterator");
    auto &loop = f.loops.back();
    if (size_t(++loop.index) == loop.output.size()) {
        f.loops.pop_back();
        return;
    }
    f.locals.at(loop.slot) = loop.output.at(loop.index);
    f.pc = i.slot;
}

static bool caused(const World &world, Position pos, Position root, uint32_t &budget) {
    const auto &cause = world.entry(root);
    if (cause.kind == "finish") root = cause.parent;
    std::vector<Position> todo{pos};
    std::set<Position> visited;
    while (!todo.empty()) {
        auto current = todo.back();
        todo.pop_back();
        if (current < root || !visited.insert(current).second) continue;
        if (current == root) return true;
        check(budget > 0, "execution budget exhausted");
        --budget;
        const auto &row = world.entry(current);
        if (row.kind == "resolve" || row.kind == "copy") todo.push_back(row.reference);
        todo.push_back(row.parent);
    }
    return false;
}

Number Runtime::lineage(Frame &f, const Instruction &i) {
    Number root = i.op == Op::caused_by ? take(f.stack) : 0;
    auto pos = world.position(take(f.stack));
    const auto &row = world.entry(pos);
    auto value = i.op == Op::publisher ? row.actor : Number(caused(world,pos,world.position(root),budget));
    Name kind = i.op == Op::publisher ? "publisher" : "caused_by";
    world.append({world.revision,f.parent,actor,"recall",row.name,kind,0,0,value,{root},Position(pos)});
    return value;
}
}
