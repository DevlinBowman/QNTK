// Keep pending operations ordered by their opening row. Exact lookups use that order without
// rearranging siblings, and both addressed and top-of-stack edits share validation and journaling.
#include "runtime/world.hpp"
#include <algorithm>

namespace strata {
void Runtime::enqueue(Frame &f, const Instruction &i) {
    check(f.stack.size() > i.slot, "queue stack underflow");
    auto first = f.stack.end() - i.slot;
    Args args(first, f.stack.end());
    f.stack.erase(first, f.stack.end());
    Number controller = take(f.stack);
    world.validate(Type::reference, controller);
    world.validate_arguments(world.game->definition(i.name).signature,args);
    auto id = world.append({world.revision,f.parent,actor,"enqueue",i.name,{},0,f.site(i),controller,args});
    if (!world.game->ranks.empty()) edits.order.insert(world.work_order,{i.name,id});
    world.queue.edit().push_back({i.name, std::move(args), controller, id});
    if (i.op==Op::enqueue) f.stack.push_back(world.event(id));
}

// Origins remain ordered even when a buried item is edited or removed.
Number World::queued_since(Number handle) const {
    const auto &items = queue.read();
    if (!handle) return Number(items.size());
    auto first = std::upper_bound(items.begin(),items.end(),position(handle),
        [](Position boundary, const Work &item) { return boundary < item.origin; });
    return Number(items.end()-first);
}

size_t World::locate_work(Number handle) const {
    auto origin = position(handle);
    const auto &items = queue.read();
    auto it = std::lower_bound(items.begin(),items.end(),origin,
        [](const Work &item, Position pos) { return item.origin < pos; });
    return it == items.end() || it->origin != origin ? items.size() : size_t(it-items.begin());
}

// Seek once per pending operation type. A work item keeps its original position
// across a rewrite, so comparing origins also breaks ties across operation types.
void Runtime::ranked_work(Frame &f, const Instruction &i) {
    const auto boundary = world.position(take(f.stack));
    const auto &order = world.work_order;
    const auto &ranks = world.game->ranks.at(f.name);
    Number best = 0;
    Position chosen = 0;
    for (auto it = order.begin(); it != order.end();) {
        check(budget > 0, "execution budget exhausted");
        --budget;
        const auto &name = it->first;
        auto first = boundary ? order.upper_bound({name,boundary}) : it;
        it = order.upper_bound({name,UINT64_MAX});
        if (first == it) continue;
        auto rank = ranks.find(name);
        if (rank == ranks.end()) {
            blocked = rejection(f,i);
            return;
        }
        const auto origin = (i.value ? std::prev(it) : first)->second;
        const bool preferred = i.value ? origin > chosen : origin < chosen;
        if (!best || rank->second < best || (preferred && rank->second == best)) {
            best = rank->second;
            chosen = origin;
        }
    }
    f.stack.push_back(chosen ? world.event(chosen) : 0);
}

void Runtime::work(Frame &f, const Instruction &i) {
    const auto &queue = world.queue.read();
    if (i.op == Op::queued) return f.stack.push_back(Number(queue.size()));
    if (i.op == Op::work_at) {
        auto depth = take(f.stack);
        check(depth > 0, "invalid work depth");
        return f.stack.push_back(size_t(depth)>queue.size() ? 0 : world.event(queue[queue.size()-depth].origin));
    }
    const auto value = i.op == Op::retarget || i.op == Op::handoff ? take(f.stack) : 0;
    const bool addressed = i.value || i.op == Op::has_work;
    auto index = addressed ? world.locate_work(take(f.stack)) : queue.size()-1;
    const bool found = index < queue.size();
    if (i.op == Op::has_work) return f.stack.push_back(found);
    if (i.op == Op::matching) return f.stack.push_back(found && queue[index].name == i.name);
    check(found, addressed ? "inactive pending work" : "no pending work");
    if (i.op == Op::resolve || i.op == Op::cancel) return settle_work(f,i,index);
    if (i.op == Op::owner) return f.stack.push_back(queue[index].owner);
    if (i.op == Op::pending) {
        check(queue[index].name == i.name, "wrong pending operation");
        return f.stack.push_back(queue[index].args.at(i.slot));
    }
    edit_work(f,i,world.queue.edit()[index],value);
}

Work Runtime::remove_work(size_t index) {
    auto &queue = world.queue.edit();
    auto item = std::move(queue.at(index));
    if (item.link) edits.links.erase(world.work_links,{item.link,item.origin});
    if (!world.game->ranks.empty()) edits.order.erase(world.work_order,{item.name,item.origin});
    queue.erase(queue.begin()+index);
    return item;
}

void Runtime::settle_work(Frame &f, const Instruction &i, size_t index) {
    check(index < INT32_MAX,"work index overflow");
    auto item = remove_work(index);
    auto id = world.append({world.revision,f.parent,actor,i.op == Op::resolve ? "resolve" : "cancel",
                            item.name,i.name,0,Number(index+1),item.owner,item.args,item.origin});
    if (i.op == Op::resolve) {
        world.validate(Type::reference, item.owner);
        enter(item.name, std::move(item.args), id, true);
        execution.frames.back().controller = item.owner;
    }
}

void Runtime::copy_work(Frame &f, Work copy, bool capture) {
    copy.origin = world.append({world.revision,f.parent,actor,"copy",copy.name,{},copy.link,0,
                                copy.owner,copy.args,copy.origin});
    if (capture) f.stack.push_back(world.event(copy.origin));
    if (copy.link) edits.links.insert(world.work_links,{copy.link,copy.origin});
    if (!world.game->ranks.empty()) edits.order.insert(world.work_order,{copy.name,copy.origin});
    world.queue.edit().push_back(std::move(copy));
}

// A new controller receives an independent lifetime. Ordinary copy_at retains
// the source link, while these copies carry only the dispatch and its provenance.
static Work source_work(const World &world, Op op, Number event, Number controller) {
    if (op == Op::copy_pending) {
        auto index = world.locate_work(event);
        const auto &queue = world.queue.read();
        check(index < queue.size(),"expected pending work");
        const auto &source = queue[index];
        return {source.name,source.args,controller,source.origin};
    }
    const auto state = world.work_state(event);
    if (op == Op::copy_resolved)
        check(Name(state.status) == "resolved","expected successfully resolved work");
    else check(Name(state.status) == "cancelled","expected cancelled work");
    const auto &row = world.entry(world.position(state.transition));
    return {row.name,row.args,controller,row.reference};
}

void Runtime::copy_from(Frame &f, const Instruction &i) {
    const auto replacement = i.slot ? take(f.stack) : 0;
    const auto controller = take(f.stack);
    auto copy = source_work(world,i.op,take(f.stack),controller);
    if (i.slot) {
        check(copy.name == i.name,"wrong copy operation");
        copy.args.at(i.slot-1) = replacement;
    }
    world.validate(Type::reference,controller);
    world.validate_arguments(world.game->definition(copy.name).signature,copy.args);
    copy_work(f,std::move(copy),true);
}

void Runtime::edit_work(Frame &f, const Instruction &i, Work &item, Number replacement) {
    if (i.op == Op::rewrite) {
        check(item.name == i.name, "wrong pending operation");
        world.append({world.revision,f.parent,actor,"rewrite",item.name,i.member,0,0,0,{},item.origin});
        if (!world.game->ranks.empty()) {
            edits.order.erase(world.work_order,{item.name,item.origin});
            edits.order.insert(world.work_order,{i.member,item.origin});
        }
        item.name = i.member;
        return;
    }
    if (i.op == Op::retarget) {
        check(item.name == i.name, "wrong pending operation");
        auto &value = item.args.at(i.slot);
        world.validate(world.game->definition(i.name).signature.params.at(i.slot).type,replacement);
        world.append({world.revision, f.parent, actor, "retarget", i.name, i.member,
                      0, value, replacement, {}, item.origin});
        value = replacement;
        return;
    }
    if (i.op == Op::handoff) {
        auto next = replacement;
        world.validate(Type::reference, next);
        world.append({world.revision,f.parent,actor,"handoff",item.name,{},0,0,0,{item.owner,next},item.origin});
        item.owner = next;
        return;
    }
    if (i.op == Op::copy) return copy_work(f,item,i.value != 0);
    throw std::logic_error("unknown pending edit");
}
}

namespace strata {
// Resolve once before enqueue. The work item keeps the concrete name, arguments and controller.
void Runtime::dispatch(Frame &frame, const Instruction &i) {
    const bool queued = i.op == Op::enqueue_by;
    const auto width = i.slot + (queued ? 2u : 1u);
    auto &stack = frame.stack;
    check(stack.size() >= width, "dispatch stack underflow");
    auto key = stack.end() - width;
    const auto &entries = world.game->routes.at(i.name);
    auto it = entries.find(*key);
    check(it != entries.end(), "unknown route key for " + i.name);
    stack.erase(key);
    if (queued) enqueue(frame,{Op::enqueue,it->second,0,i.slot});
    else invoke(frame,{Op::invoke,it->second,0,i.slot});
}
}
