// Partition a frozen event sequence once. Its first-occurrence order and
// both search orders survive decisions via the existing immutable list store.
#include "runtime/world.hpp"
#include <algorithm>

namespace strata {
namespace {
enum Column { heads, by_head, by_key };

// A descriptor contains the tuple followed by its member-list handle.
Number representative(const World &world, Number descriptor) {
    const auto &record = world.items(descriptor);
    check(record.size() >= 2,"invalid group descriptor");
    return world.items(record.back()).at(0);
}

const Args &descriptor_for(const World &world, Number index, Number head) {
    check(index != 0,"expected group representative");
    const auto &order = world.items(world.items(index).at(by_head));
    auto it = std::lower_bound(order.begin(),order.end(),head,[&](Number descriptor, Number id) {
        return representative(world,descriptor) < id;
    });
    check(it != order.end() && representative(world,*it) == head,"expected group representative");
    return world.items(*it);
}

bool before(const Args &a, const Args &b) {
    check(a.size() >= 2 && a.size() == b.size(),"invalid group descriptor");
    return std::lexicographical_compare(a.begin(),a.end()-1,b.begin(),b.end()-1);
}

Number matching(const World &world, Number index, const Args &key) {
    if (!index) return 0;
    const auto &order = world.items(world.items(index).at(by_key));
    auto it = std::lower_bound(order.begin(),order.end(),key,[&](Number descriptor, const Args &target) {
        return before(world.items(descriptor),target);
    });
    if (it == order.end() || before(key,world.items(*it))) return 0;
    return world.items(*it).back();
}
}

Number Runtime::index_groups(const Loop &loop, size_t width) {
    const auto &events = world.items(loop.list);
    check(loop.output.size() == width * events.size(),"incomplete group keys");
    std::map<Args,Args> buckets;
    Args first, ordered;
    auto start = loop.output.begin();
    for (auto event : events) {
        auto &bucket = buckets[Args(start,start+width)];
        if (bucket.empty()) first.push_back(event);
        bucket.push_back(event);
        start += width;
    }
    for (auto &[key,items] : buckets) {
        Args descriptor = key;
        descriptor.push_back(world.list(std::move(items)));
        ordered.push_back(world.list(std::move(descriptor)));
    }
    auto sorted = world.list(ordered);
    std::sort(ordered.begin(),ordered.end(),[&](Number a,Number b) {
        return representative(world,a) < representative(world,b);
    });
    return world.list({world.list(std::move(first)),world.list(std::move(ordered)),sorted});
}

Number Runtime::project_group(Frame &f, const Instruction &i) {
    const auto index = f.locals.at(i.slot);
    if (i.op == Op::group_heads) return index ? world.items(index).at(heads) : 0;
    const auto &key = descriptor_for(world,index,take(f.stack));
    if (i.op == Op::group_key) return key.at(i.value);
    if (i.slot == size_t(i.value)) return key.back();
    return matching(world,f.locals.at(i.value),key);
}
}
