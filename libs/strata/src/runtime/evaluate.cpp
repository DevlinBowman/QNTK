// Evaluate expressions against the current frame. All numeric operations use checked integer semantics.
#include "runtime/world.hpp"
#include <algorithm>

namespace strata {
namespace {
Number checked(int64_t value) {
    check(value >= INT32_MIN && value <= INT32_MAX, "integer overflow");
    return static_cast<Number>(value);
}

Number binary(Op op, Number a, Number b) {
    switch (op) {
    case Op::plus: return checked(int64_t(a) + b);
    case Op::minus: return checked(int64_t(a) - b);
    case Op::multiply: return checked(int64_t(a) * b);
    case Op::divide: check(b != 0, "division by zero"); return checked(int64_t(a) / b);
    case Op::minimum: return std::min(a, b);
    case Op::maximum: return std::max(a, b);
    case Op::equal: return a == b;
    case Op::earlier: return a > b;
    case Op::latest: return std::min(a,b);
    case Op::less: return a < b;
    case Op::both: return a && b;
    case Op::either: return a || b;
    default: throw std::logic_error("invalid expression");
    }
}
}

Number Runtime::indexed(Frame &f, const Instruction &i) {
    auto key = take(f.stack);
    if (i.op == Op::has_value) return world.has_value(i.name,key);
    if (i.op == Op::lookup) return world.list(world.matching(i.name,key));
    if (i.op == Op::lookup_pair) return world.list(world.matching(i.name,take(f.stack),i.member,key));
    if (i.op == Op::owners) return world.list(world.member_owners(i.name,key));
    if (i.op == Op::assigned) return world.claims.count({key,i.name});
    return world.members.count({key,i.name,take(f.stack)});
}

static Number compare_or_calculate(const World &world, Args &stack, const Instruction &i) {
    const auto right = take(stack);
    if (i.op == Op::negate) return !right;
    if (i.op == Op::absolute) return checked(std::abs(int64_t(right)));
    const auto left = take(stack);
    if (i.op == Op::between) {
        const auto value = take(stack);
        return left <= value && value <= right;
    }
    if (i.op == Op::equal && i.value) return world.items(left) == world.items(right);
    return binary(i.op,left,right);
}

static Number pending_occurrences(World &world, const Name &order) {
    const auto &queue = world.queue.read();
    Args items;
    items.reserve(queue.size());
    if (order=="oldest") {
        for (const auto &item : queue) items.push_back(world.event(item.origin));
    } else {
        for (auto it = queue.rbegin(); it != queue.rend(); ++it) items.push_back(world.event(it->origin));
    }
    return world.list(std::move(items));
}

static Number authority(const World &world, Frame &frame, Op op) {
    const auto through = take(frame.stack);
    const auto info = world.work_control(take(frame.stack),through);
    return op == Op::work_controller ? info.controller : info.handoff;
}

static Number work_evidence(const World &world, Frame &f, const Instruction &i) {
    auto &stack = f.stack;
    switch (i.op) {
    case Op::copied_from: return world.event(world.entry(world.work_origin(take(stack))).reference);
    case Op::work_is: return i.name == world.work_state(take(stack)).status;
    case Op::queued_since: return world.queued_since(take(stack));
    case Op::queue_revision: return world.queue_edits.empty() ? 0 : world.event(world.queue_edits.back());
    case Op::work_controller: case Op::work_handoff: return authority(world,f,i.op);
    case Op::work_position: return world.work_position(take(stack));
    case Op::removed_work: {
        const auto removal = world.position(take(stack));
        if (!removal) return 0;
        const auto origin = world.entry(removal).reference;
        const auto found = world.progress.find(origin);
        check(found != world.progress.end() && found->second.transition == removal,"expected a work removal");
        return world.event(origin);
    }
    case Op::work_transition: return world.work_state(take(stack)).transition;
    case Op::work_end: return world.work_state(take(stack)).completion;
    case Op::queue_removal: return world.queue_removals.empty() ? 0 : world.event(world.queue_removals.back());
    default: throw std::logic_error("invalid work evidence");
    }
}

static Number recover_reference(World &world, Op op, Number id) {
    if (op == Op::optional_items && !id) return 0;
    world.validate(Type::reference,id);
    return op == Op::optional_items ? world.list({id}) : id;
}

Number Runtime::evaluate(Frame &f, const Instruction &i) {
    auto &stack = f.stack;
    switch (i.op) {
    case Op::routed: return world.game->routes.at(i.name).count(take(stack));
    case Op::literal: return i.value;
    case Op::arg: return f.args.at(i.slot);
    case Op::original: return f.original.at(i.slot);
    case Op::opening: return 0;
    case Op::packet_anchor: return world.event(world.packet_of(f.parent));
    case Op::anchor: return world.event(f.anchor);
    case Op::cursor: return world.cursor(f.parent,actor);
    case Op::measure:
        return world.measure(i.slot,world.game->history.measures.at(i.slot).key.empty()?0:take(stack));
    case Op::outcomes: return world.list(world.outcomes(i.name,world.position(take(stack)),i.slot));
    case Op::action_of: case Op::chain_of: case Op::group_of: case Op::group_size:
    case Op::packet_of: case Op::work_of: case Op::group_member: return inspect_context(f,i);
    case Op::caused_by: case Op::publisher: return lineage(f,i);
    case Op::copied_from: case Op::work_is: case Op::queued_since: case Op::queue_revision: case Op::queue_removal:
    case Op::work_controller: case Op::work_handoff: case Op::work_position:
    case Op::removed_work: case Op::work_transition: case Op::work_end:
        return work_evidence(world,f,i);
    case Op::protected_choice: return world.protected_choice();
    case Op::waiting: return !world.suspended.read().empty();
    case Op::actor: return actor;
    case Op::controller: return f.controller;
    case Op::has_member: case Op::owners: case Op::assigned: case Op::lookup: case Op::lookup_pair: case Op::has_value:
        return indexed(f,i);
    case Op::get: return world.read(take(stack), i.name);
    case Op::local: return f.locals.at(i.slot);
    case Op::changed: case Op::count_by: case Op::history_by: case Op::is_event: case Op::seen: case Op::last: case Op::historical:
    case Op::ancestor: case Op::event_result:
    case Op::created_since: case Op::retired_since:
    case Op::existed: case Op::events_by: case Op::history_through:
    case Op::history: case Op::event_count: case Op::event_arg: case Op::at_position:
        return evidence(f, i);
    case Op::remember: return take(stack);
    case Op::optional_items: case Op::recover: return recover_reference(world,i.op,take(stack));
    case Op::work_items: return pending_occurrences(world,i.name);
    case Op::live: return world.live.count(take(stack));
    case Op::within_limits: return within_limits(f,i);
    case Op::selection_options: case Op::can_reserve: case Op::distinct_options: return distinct_options(f,i);
    case Op::select_by: case Op::align:
    case Op::merge_ids: case Op::merge_unique: case Op::unique_by: case Op::unique: case Op::entities: case Op::empty: case Op::append: case Op::erase:
    case Op::contains: case Op::count: case Op::prefix: case Op::nth: case Op::shuffle: return collection(f, i);
    case Op::group_heads: case Op::group_key: case Op::group_members: return project_group(f,i);
    case Op::sample: {
        auto high = take(stack);
        return sample(take(stack), high, f.parent);
    }
    default: return compare_or_calculate(world,stack,i);
    }
}
}
