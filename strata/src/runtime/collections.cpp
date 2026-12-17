// Ordered immutable identity sequences support frozen iteration, stable filtering and reproducible sampling.
#include "runtime/world.hpp"
#include <algorithm>
#include <iterator>
#include <functional>
#include <unordered_set>
#include <unordered_map>

namespace strata {
static constexpr size_t collection_limit = 65536;
Number World::list(Args data) {
    if (data.empty()) return 0;
    check(lists.size() < INT32_MAX && data.size() <= collection_limit, "collection limit");
    lists.emplace_back(std::move(data));
    return Number(lists.size() - 1);
}

const Args &World::items(Number handle) const {
    check(handle >= 0 && size_t(handle) < lists.size(), "invalid list");
    return lists[handle];
}

Number Runtime::sample(Number lo, Number hi, Position parent) {
    check(lo <= hi, "empty sample interval");
    const uint64_t width = int64_t(hi) - lo + 1;
    const uint64_t space = uint64_t(1) << 32;
    do {
        world.random = world.random * 1664525u + 1013904223u;
    } while (world.random >= space - space % width);
    Number result = Number(int64_t(lo) + int64_t(world.random % width));
    record(parent, "sample", "integer", {lo, hi}, result);
    return result;
}

// Relate two frozen columns without rereading properties that might have
// changed during a choice. Preserve the requested order, including duplicates.
static Number project(World &world, Args &stack, Op op) {
    const auto request = take(stack);
    const auto &values = world.items(take(stack));
    const auto &keys = world.items(take(stack));
    check(keys.size() == values.size(),"unequal column lengths");
    Args result;
    if (op == Op::select_by) {
        for (size_t i=0; i<keys.size(); ++i)
            if (values[i] == request) result.push_back(keys[i]);
    } else {
        std::unordered_map<Number,Number> mapping;
        mapping.reserve(keys.size());
        for (size_t i=0; i<keys.size(); ++i)
            check(mapping.emplace(keys[i],values[i]).second,"duplicate mapping key");
        for (auto key : world.items(request)) {
            auto it = mapping.find(key);
            check(it != mapping.end(),"missing mapping key");
            result.push_back(it->second);
        }
    }
    return world.list(std::move(result));
}

// Merge filtered index buckets in identity order even after an item retires.
// Ordinary union preserves caller order and has a different contract.
static Number merge_ids(World &world, Args &stack) {
    const auto right = take(stack);
    const auto left = take(stack);
    const auto &a = world.items(left);
    const auto &b = world.items(right);
    auto ordered = [](const Args &ids) {
        return std::adjacent_find(ids.begin(),ids.end(),std::greater_equal<Number>()) == ids.end();
    };
    check(ordered(a) && ordered(b),"expected strictly increasing identities");
    if (a.empty()) return right;
    if (b.empty()) return left;
    Args result;
    result.reserve(a.size()+b.size());
    std::set_union(a.begin(),a.end(),b.begin(),b.end(),std::back_inserter(result));
    return world.list(std::move(result));
}

Number Runtime::collection(Frame &f, const Instruction &i) {
    auto &s = f.stack;
    if (i.op == Op::merge_ids) return merge_ids(world,s);
    if (i.op == Op::select_by || i.op == Op::align) return project(world,s,i.op);
    if (i.op == Op::entities) return world.list(Args(world.live.begin(), world.live.end()));
    if (i.op == Op::empty) return 0;
    if (i.op == Op::count) return Number(world.items(take(s)).size());
    if (i.op == Op::unique || i.op == Op::merge_unique || i.op == Op::unique_by) {
        const auto right = i.op == Op::merge_unique ? take(s) : 0;
        const auto left = take(s);
        Args result;
        std::unordered_set<Number> seen;
        for (auto handle : {left,right})
            for (auto id : world.items(handle)) {
                auto key = i.op == Op::unique_by ? world.read(id, i.name) : id;
                if (seen.insert(key).second) result.push_back(id);
            }
        return world.list(std::move(result));
    }
    if (i.op == Op::shuffle) {
        auto result = world.items(take(s));
        for (Number n = Number(result.size()); n > 1; --n)
            std::swap(result[n-1], result[sample(0, n-1, f.parent)]);
        return world.list(std::move(result));
    }
    auto value = take(s);
    const auto &items = world.items(take(s));
    if (i.op == Op::prefix) {
        check(value >= 0, "negative count");
        return world.list(Args(items.begin(), items.begin() + std::min(items.size(), size_t(value))));
    }
    if (i.op == Op::nth) {
        check(value > 0 && size_t(value) <= items.size(), "invalid list index");
        return items[value - 1];
    }
    const auto found = std::find(items.begin(), items.end(), value);
    if (i.op == Op::contains) return found != items.end();
    auto result = items;
    if (i.op == Op::append) result.push_back(value);
    else {
        check(found != items.end(), "missing member");
        result.erase(result.begin() + (found - items.begin()));
    }
    return world.list(std::move(result));
}

// Apply the bound to returned identities, even when many sources share
// the same members. An existential query stops on the first witness.
static bool collect(World &world, Loop &loop, Op mode, Number value) {
    if (mode == Op::any) return value != 0;
    if (mode == Op::flat_refs || mode == Op::gather_refs || mode == Op::collect_events) {
        for (auto id : world.items(value)) {
            if (mode == Op::gather_refs && !loop.seen.insert(id).second) continue;
            check(loop.output.size() < collection_limit, "collection limit");
            loop.output.push_back(id);
        }
    } else if (mode == Op::map_refs) loop.output.push_back(value);
    else if (value) loop.output.push_back(world.items(loop.list).at(loop.index));
    return false;
}

void Runtime::iterate(Frame &f, const Instruction &i) {
    if (i.op != Op::collect && i.op != Op::next && i.op != Op::index_next) {
        auto list = take(f.stack);
        const auto &items = world.items(list);
        if (items.empty()) {
            f.pc = i.slot;
            if (i.op != Op::each) f.stack.push_back(0);
            return;
        }
        f.loops.push_back({list, 0, i.value, {}});
        store_local(f.locals, i.value, items.front());
        return;
    }
    check(!f.loops.empty(), "missing iterator");
    auto &loop = f.loops.back();
    const auto &items = world.items(loop.list);
    const auto mode = static_cast<Op>(i.value);
    if (i.op == Op::index_next) {
        check(i.value > 0 && size_t(i.value) <= f.stack.size(),"missing group key");
        auto first = f.stack.end() - i.value;
        loop.output.insert(loop.output.end(),first,f.stack.end());
        f.stack.erase(first,f.stack.end());
    }
    if (i.op == Op::collect && collect(world,loop,mode,take(f.stack))) {
        f.stack.push_back(true);
        f.loops.pop_back();
        return;
    }
    if (size_t(++loop.index) < items.size()) {
        f.locals.at(loop.slot) = items.at(loop.index);
        f.pc = i.slot;
        return;
    }
    if (i.op == Op::index_next) f.stack.push_back(index_groups(loop,i.value));
    if (i.op == Op::collect)
        f.stack.push_back(mode == Op::any ? 0 : world.list(std::move(loop.output)));
    f.loops.pop_back();
}
}
