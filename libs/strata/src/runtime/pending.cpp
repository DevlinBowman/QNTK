// Preserve the exact offer across suspension and validate both automatic and player replies against it.
#include "runtime/world.hpp"
#include <algorithm>

namespace strata {
// The caller's instruction stays current until its callee returns. Looking up
// that instruction also works on restored frames with no bound pointers.
const Rule *World::current_rule(const Frame &frame) const {
    if (frame.phase==1) return nullptr;
    const auto &def=game->definition(frame.name);
    const auto &rules=frame.phase==0 ? def.before : def.after;
    return &rules.at(frame.rule);
}

const Instruction &World::current_instruction(const Frame &frame) const {
    const auto *rule=current_rule(frame);
    const auto &program=rule ? rule->code : game->definition(frame.name).body;
    return program.at(frame.pc - 1);
}

bool World::in_scope(const Execution &run, bool Instruction::*flag) const {
    for (const auto &frame : run.frames) {
        if (current_instruction(frame).*flag) return true;
    }
    return false;
}

bool World::protected_choice() const {
    const auto &paused = suspended.read();
    return !paused.empty() && in_scope(paused.back(), &Instruction::exclusive);
}

void Runtime::choice_requirement(Frame &f, const Instruction &i) {
    Number eligible = take(f.stack), minimum = take(f.stack), chooser = take(f.stack);
    const bool handled = i.op == Op::report_choice;
    // After delegation the original chooser may survive only as historical evidence.
    world.validate(handled ? Type::identity : Type::reference,chooser);
    check(eligible >= 0 && minimum >= 0,"invalid choice count");
    if (i.op == Op::require_pool && eligible >= minimum) return;
    const char *code = eligible >= minimum ? "choice.invalidated" :
                       eligible ? "choice.insufficient" : "choice.empty";
    auto &d = diagnostics.add("availability",code,"selection",
                              handled ? "selection unavailable" : i.name.c_str());
    d.minimum = minimum;
    d.eligible = eligible;
    d.chooser = chooser;
    label(d.operation,f.name.c_str());
    if (handled) label(d.policy,i.name.c_str());
    else {
        blocked = rejection(f,i);
        unavailable = true;
    }
}

// Membership belongs to the original offer. Only a live response also
// requires the selected reference to remain valid in the current world.
bool World::offered(const Request &q, Number value) const {
    if (!q.choices) return value >= q.low && value <= q.high;
    const auto &options = items(q.choices);
    return std::find(options.begin(),options.end(),value)!=options.end();
}

// Both player input and a policy-supplied singleton answer belong to the
// original request. Only a player may decline and only in an optional scope.
void Runtime::respond(Execution &resume, const Args &values, bool forced) {
    auto &q = resume.request;
    auto &frame = resume.frames.back();
    if (values.empty()) {
        const auto &question = world.current_instruction(frame);
        if (!question.allows_decline()) invalid_input("input.required","required input cannot be declined");
        frame.pc = question.slot;
    } else {
        check(values.size() == 1, "invalid answer");
        if (!world.offered(q,values.front())) invalid_input("input.not_offered","not offered");
        if (q.choices) world.validate(choice_type(world.entry(q.id)),values.front());
        frame.stack.push_back(values.front());
    }
    world.append({world.revision,q.id,q.chooser,values.empty() ? "decline" : "answer",
                  q.name,forced ? "forced" : "",0,0,0,values});
    q = {};
}

static void settle_unique(Runtime &rt, const Request &q) {
    if (q.choices) {
        const auto &items = rt.world.items(q.choices);
        if (items.size()==1) rt.respond(rt.execution,{items.front()},true);
    } else if (q.low==q.high) rt.respond(rt.execution,{q.low},true);
}

static void validate_offer(const Request &q, const Instruction &i) {
    const bool selection = i.op != Op::prompt;
    // Declining remains a valid response when no number is available.
    if (selection ? !q.choices : q.low > q.high && !i.allows_decline()) {
        const char *reason = selection ? "no candidates" : "empty offer";
        auto &d = diagnostics.add("availability",selection ? "choice.empty" : "choice.bounds","suspend",reason);
        d.minimum = 1;
        d.chooser = q.chooser;
        label(d.constraint,q.name.c_str());
        throw std::invalid_argument(reason);
    }
}

void Runtime::interact(Frame &f, const Instruction &i) {
    if (i.op == Op::chooser || i.op == Op::transfer || i.op == Op::request_event || i.op == Op::request_work) {
        check(!world.suspended.read().empty(), "no request");
        const auto &waiting = world.suspended.read().back().request;
        if (i.op == Op::chooser) return f.stack.push_back(waiting.chooser);
        if (i.op == Op::request_event) return f.stack.push_back(world.event(waiting.id));
        if (i.op == Op::request_work) return f.stack.push_back(world.event(world.entry(waiting.id).reference));
        auto next = take(f.stack);
        world.validate(Type::reference, next);
        world.append({world.revision,f.parent,actor,"transfer",waiting.name,{},0,0,0,
                      {waiting.chooser,next},waiting.id});
        world.suspended.edit().back().request.chooser = next;
        return;
    }
    Position origin = 0;
    if (i.links_work()) {
        const auto work = take(f.stack);
        check(world.locate_work(work) < world.queue.read().size(),"inactive selection work");
        origin = world.position(work);
    }
    auto &q = execution.request;
    q.name = i.name;
    const bool selection = i.op != Op::prompt;
    if (selection) {
        q.choices = take(f.stack);
        const auto type = i.offers_events() ? Type::event : Type::reference;
        for (auto id : world.items(q.choices)) world.validate(type, id);
    } else {
        q.high = take(f.stack);
        q.low = take(f.stack);
    }
    q.chooser = take(f.stack);
    world.validate(Type::reference, q.chooser);
    validate_offer(q,i);
    Args offer{q.chooser,q.low,q.high,q.choices};
    if (i.allows_decline()) offer.push_back(1);
    q.id = world.append({world.revision,f.parent,actor,"request",q.name,i.request_kind(),
                         0,0,0,std::move(offer),origin});
    if (i.member=="forced") settle_unique(*this,q);
    if (q.id) check(!world.in_scope(execution, &Instruction::atomic), "cannot suspend inside atomic scope");
}

}
