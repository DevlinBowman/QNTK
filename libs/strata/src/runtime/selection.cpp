// Return every first choice that leaves an injective assignment for later slots.
// One matching and a reachability pass replace a separate search for each choice.
#include "runtime/world.hpp"
#include <algorithm>
#include <unordered_set>

namespace strata {
namespace {
using Ids = std::unordered_set<Number>;

class Matching {
    const Ids &reserved;
    const std::vector<const Args *> &pools;
    std::unordered_map<Number,size_t> owner;
    std::vector<Number> choice;
    std::vector<size_t> visited, parent;
    uint32_t &budget;
    size_t work = 0;

    void account() {
        if (work++ % 64 == 0) {
            check(budget > 0,"execution budget exhausted");
            --budget;
        }
    }

    void assign(size_t slot, Number item) {
        while (slot) {
            owner[item] = slot;
            std::swap(choice[slot],item);
            slot = parent[slot];
        }
    }

    // Follow alternating edges from a new slot to an unused item. Walk back
    // through parent slots to relocate earlier assignments without recursion.
    bool extend(size_t root) {
        std::vector<size_t> search{root};
        visited[root] = root;
        parent[root] = 0;
        for (size_t k = 0; k < search.size(); ++k) {
            const auto slot = search[k];
            for (auto item : *pools[slot]) {
                account();
                if (reserved.count(item)) continue;
                auto it = owner.find(item);
                if (it == owner.end()) {
                    assign(slot,item);
                    return true;
                }
                const auto next = it->second;
                if (visited[next] == root) continue;
                visited[next] = root;
                parent[next] = slot;
                search.push_back(next);
            }
        }
        return false;
    }

    // An occupied item can be freed if its slot can move to an unused item
    // directly or through another movable slot.
    std::vector<bool> movable() {
        std::vector<std::vector<size_t>> dependents(pools.size());
        std::vector<bool> free(pools.size());
        std::vector<size_t> search;
        for (size_t slot = 1; slot < pools.size(); ++slot) {
            for (auto item : *pools[slot]) {
                account();
                if (reserved.count(item)) continue;
                auto it = owner.find(item);
                if (it == owner.end()) {
                    free[slot] = true;
                    search.push_back(slot);
                    break;
                }
                if (it->second != slot) dependents[it->second].push_back(slot);
            }
        }
        for (size_t k = 0; k < search.size(); ++k) {
            for (auto slot : dependents[search[k]]) {
                if (free[slot]) continue;
                free[slot] = true;
                search.push_back(slot);
            }
        }
        return free;
    }

public:
    Matching(const Ids &taken, const std::vector<const Args *> &options, uint32_t &fuel)
        : reserved(taken), pools(options), choice(options.size()), visited(options.size()),
          parent(options.size()), budget(fuel) {}

    Args viable() {
        for (size_t i = 1; i < pools.size(); ++i) if (!extend(i)) return {};
        const auto flexible = movable();
        Ids seen;
        Args result;
        for (auto item : *pools.front()) {
            account();
            if (reserved.count(item) || !seen.insert(item).second) continue;
            auto it = owner.find(item);
            if (it == owner.end() || flexible[it->second]) result.push_back(item);
        }
        return result;
    }
};
}

// A shared limit applies to the whole group, including claims made through
// different operations. Compare before adding so overcommitment cannot overflow.
bool Runtime::within_limits(Frame &f, const Instruction &i) {
    struct Usage { Number amount = 0, limit = INT32_MAX; };
    std::unordered_map<Number,Usage> groups;
    const auto width = i.slot * 3;
    check(f.stack.size() >= width, "missing capacity operands");
    const auto first = f.stack.size() - width;
    bool allowed = true;
    for (size_t at = first; at < f.stack.size(); at += 3) {
        auto &usage = groups[f.stack[at]];
        const auto limit = f.stack[at+1], amount = f.stack[at+2];
        usage.limit = std::min(usage.limit,limit);
        if (amount < 0 || usage.limit < usage.amount || amount > usage.limit - usage.amount) {
            allowed = false;
            break;
        }
        usage.amount += amount;
    }
    f.stack.resize(first);
    return allowed;
}

// Identical pools need only a count of unique unreserved candidates.
// Keep the original order when a caller also needs to offer the choices.
static Args available(const Args &pool, Ids seen, size_t needed, bool check_only) {
    Args result;
    for (auto item : pool) {
        if (!seen.insert(item).second) continue;
        result.push_back(item);
        if (check_only && result.size() == needed) break;
    }
    if (result.size() < needed) return {};
    return result;
}

Number Runtime::distinct_options(Frame &f, const Instruction &i) {
    const bool counted = i.op != Op::distinct_options;
    const bool check_only = i.op == Op::can_reserve;
    const auto width = counted ? 2u : 1u;
    check(f.stack.size() >= i.slot*width+1, "missing selection operands");
    const auto first = f.stack.size()-i.slot*width;
    const auto &taken = world.items(f.stack[first-1]);
    std::vector<const Args *> pools;
    bool possible = true;
    for (size_t at=first; at<f.stack.size(); at+=width) {
        const auto count = counted ? f.stack[at+1] : 1;
        if (!count) continue;
        const auto &items = world.items(f.stack[at]);
        if (count < 0 || size_t(count) > items.size()) {
            possible = false;
            break;
        }
        check(pools.size()+size_t(count) <= 65536, "selection budget exhausted");
        pools.insert(pools.end(),size_t(count),&items);
    }
    f.stack.resize(first-1);
    if (!possible) return 0;
    if (pools.empty()) return check_only;
    Ids reserved(taken.begin(),taken.end());
    const auto same = [&](const Args *pool) { return pool == pools.front(); };
    auto result = std::all_of(pools.begin(),pools.end(),same)
        ? available(*pools.front(),std::move(reserved),pools.size(),check_only)
        : Matching(reserved,pools,budget).viable();
    return check_only ? !result.empty() : world.list(std::move(result));
}
}
