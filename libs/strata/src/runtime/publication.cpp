// Publish an ordered set of validated facts before dispatching any reactions. The current fact's
// existing frame and journal parent identify the next member, including after a suspended reaction.
#include "runtime/world.hpp"

namespace strata {
// In a discarded query, a field projection with no evidence readers only needs
// the live read. Preserve the two event identities and normal dispatch budget.
static bool inspect_read(Runtime &rt,const Instruction &i,Number &argument) {
    constexpr unsigned cost=7; // before, arg, get, finish, completion, after, pop
    if (rt.budget<cost || rt.execution.frames.size()>=48 || rt.world.watermark>INT32_MAX-2) return false;
    const auto &d=rt.world.game->definition(i.name);
    if (!d.inspect_field) return false;
    argument=rt.world.read(argument,d.body[1].name);
    rt.world.reserve_event();
    rt.world.reserve_event();
    rt.budget-=cost;
    return true;
}

void Runtime::invoke(Frame &f, const Instruction &i) {
    auto &stack = f.stack;
    check(stack.size() >= i.slot, "call stack underflow");
    if (inspecting && i.op==Op::invoke && i.slot==1 && inspect_read(*this,i,stack.back())) return;
    auto first = stack.end() - i.slot;
    Args args(first, stack.end());
    stack.erase(first, stack.end());
    const Number site = f.site(i);
    if (i.op == Op::collect_fact) {
        world.validate_arguments(world.game->definition(i.name).signature,args);
        staged.push_back({world.revision,0,actor,"fact",i.name,{},0,site,0,std::move(args)});
        return;
    }
    enter(i.name,std::move(args),f.parent,false,site);
    if (i.op == Op::publish) stack.push_back(world.event(execution.frames.back().anchor));
}

void Runtime::release(Frame &f) {
    if (staged.empty()) return f.stack.push_back(0);
    check(execution.frames.size() < 48, "operation depth exceeded");
    const auto group = record(f.parent,"publication",f.name,{},Number(staged.size()));
    for (auto &row : staged) {
        row.parent = group;
        world.append(std::move(row));
    }
    staged.clear();
    f.stack.push_back(world.event(group));
    auto &first = execution.frames.emplace_back();
    first.controller = f.controller;
    deliver(first,group+1);
}

void Runtime::deliver(Frame &f, Position pos) {
    const auto &row = world.entry(pos);
    check(row.kind == "fact", "invalid publication member");
    f.definition = &world.game->definition(row.name);
    f.name = row.name;
    f.args = f.original = row.args;
    f.anchor = f.parent = pos;
    f.phase = 2;
    f.rule = 0;
}

bool Runtime::next_member(Frame &f) {
    const auto parent = world.entry(f.anchor).parent;
    if (!parent) return false;
    const auto &group = world.entry(parent);
    if (group.kind != "publication" || f.anchor == parent + Position(group.after)) return false;
    check(group.after > 0 && f.anchor < parent + Position(group.after), "invalid publication cursor");
    deliver(f,f.anchor+1);
    return true;
}
}
