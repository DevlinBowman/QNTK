// Index lifetime dependencies independently of control and program arguments.
// A source can release its exact pending occurrences even beneath unrelated work.
#include "runtime/world.hpp"
#include <algorithm>
#include <limits>
#include <unordered_set>

namespace strata {
static Number linked_work(World &world, Number sources) {
    Args matches;
    const auto &subjects = world.items(sources);
    std::unordered_set<Number> visited;
    for (auto source : subjects) {
        if (subjects.size() > 1 && !visited.insert(source).second) continue;
        world.validate(Type::reference,source);
        auto it = world.work_links.lower_bound({source,0});
        while (it != world.work_links.end() && it->first == source) {
            matches.push_back(world.event(it->second));
            ++it;
        }
    }
    // Negative event handles increase in magnitude with queue admission.
    if (visited.size() > 1) std::sort(matches.begin(),matches.end());
    else std::reverse(matches.begin(),matches.end());
    return world.list(std::move(matches));
}

static Number newest(const World &world, Number source) {
    auto it = world.work_links.upper_bound({source,std::numeric_limits<Position>::max()});
    check(it != world.work_links.begin(),"no linked work");
    --it;
    check(it->first == source,"no linked work");
    return world.event(it->second);
}

void Runtime::associations(Frame &f, const Instruction &i) {
    const auto &queue = world.queue.read();
    if (i.op == Op::linked) {
        Args subjects;
        for (auto it = queue.rbegin(); it != queue.rend(); ++it)
            if (it->link) subjects.push_back(it->link);
        return f.stack.push_back(world.list(std::move(subjects)));
    }
    if (i.op == Op::linked_work) return f.stack.push_back(linked_work(world,take(f.stack)));
    if (i.op == Op::linked_source) {
        auto index = world.locate_work(take(f.stack));
        check(index < queue.size() && queue[index].link,"expected linked work");
        return f.stack.push_back(queue[index].link);
    }
    auto subject = take(f.stack);
    world.validate(Type::reference, subject);
    if (i.op == Op::link) {
        check(!queue.empty() && !queue.back().link, "expected unbound pending work");
        auto &item = world.queue.edit().back();
        item.link = subject;
        edits.links.insert(world.work_links,{subject,item.origin});
        world.append({world.revision,f.parent,actor,"link",item.name,{},subject,0,0,{},item.origin});
        return;
    }
    const auto handle = i.value ? take(f.stack) : newest(world,subject);
    auto index = world.locate_work(handle);
    check(index < queue.size() && queue[index].link == subject,"wrong work dependency");
    check(index < INT32_MAX,"work index overflow");
    auto item = remove_work(index);
    world.append({world.revision,f.parent,actor,"withdraw",item.name,{},subject,
                  Number(index+1),0,item.args,item.origin});
    if (i.value) f.stack.push_back(Number(index+1));
}
}
