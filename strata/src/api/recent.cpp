// Merge the tails of existing occurrence indexes for a trusted host. Even a
// late observer can read a bounded window without materializing the entire history.
#include "api/boundary.hpp"
#include <algorithm>
#include <queue>
#include <unordered_set>

using namespace strata;

namespace {
struct Tail {
    const World::Positions *rows;
    size_t count;
    Position last() const { return (*rows)[count-1]; }
    bool operator<(const Tail &other) const { return last() < other.last(); }
};

struct Window {
    std::priority_queue<Tail> sources;
    uint32_t total = 0;

    void include(const World &world, const Name &key, Position through) {
        check(!world.game->definition(key).transient,"history unavailable for "+key);
        auto found = world.occurrences.find(key);
        if (found == world.occurrences.end()) return;
        const auto &rows = found->second;
        auto stop = std::upper_bound(rows.begin(),rows.end(),through);
        if (stop == rows.begin()) return;
        auto count = size_t(stop - rows.begin());
        sources.push({&rows,count});
        total += uint32_t(count);
    }

    void write(const World &world, st_event *items, uint32_t capacity) {
        for (auto n = std::min(total,capacity); n; --n) {
            auto tail = sources.top();
            sources.pop();
            items[n-1] = world.event(tail.last());
            if (--tail.count) sources.push(tail);
        }
    }
};
}

int st_recent(const st_session *s, const char *const *names, uint32_t name_count, st_event through,
              st_event *items, uint32_t capacity, uint32_t *total) {
    return status([&] {
        const auto &world = required(s).value;
        check(names && name_count,"expected event names");
        check(items || !capacity,"missing event buffer");
        auto &count = required(total);
        auto stop = world.position(through);
        std::unordered_set<Name> seen;
        Window window;
        for (uint32_t i=0; i<name_count; ++i) {
            auto key = text(names[i]);
            if (seen.insert(key).second) window.include(world,key,stop);
        }
        window.write(world,items,capacity);
        count = window.total;
    });
}
