// Advance explicit frames so a request inside any nested call preserves its exact caller and next instruction.
#include "runtime/world.hpp"

namespace strata {
// Follow the actual call stack for routes selected from live data. A restored
// frame may still be waiting to have its definition pointer rebound.
static void reject_reentry(const World &world,const Execution &execution,const Name &name) {
    Name path;
    const Rule *rule=nullptr;
    for (const auto &frame:execution.frames) {
        if (path.empty() && frame.name!=name) continue;
        path+=frame.name+" -> ";
        rule=world.current_rule(frame);
        if (rule) path+=rule->name+" -> ";
    }
    if (path.empty()) return;
    const auto message="recursive call "+path+name;
    auto &report=diagnostics.add("fault","execution.recursive_call","execute",message.c_str());
    label(report.operation,name.c_str());
    label(report.constraint,rule ? rule->name.c_str() : execution.frames.back().name.c_str());
    throw std::invalid_argument(message);
}

void Runtime::enter(const Name &name, Args args, Position parent, bool discard, Number site) {
    auto &frames = execution.frames;
    check(frames.size() < 48, "operation depth exceeded");
    const auto &definition = world.game->definition(name);
    if (definition.recursion==Recursion::guarded) reject_reentry(world,execution,name);
    const auto &s = definition.signature;
    world.validate_arguments(s,args);
    Number controller = frames.empty() ? actor : frames.back().controller;
    frames.emplace_back();
    auto &f = frames.back();
    f.definition = &definition;
    f.name = name;
    f.controller = controller;
    f.args = f.original = std::move(args);
    f.discard = discard;
    const bool fact = s.kind == "fact";
    if (definition.transient) {
        world.reserve_event();
        if (fact) world.observe(name,f.args);
        f.anchor=f.parent=parent;
    } else f.anchor = f.parent = world.append({world.revision,parent,actor,fact ? "fact" : "begin",
                                        name,definition.scope,0,site,0,f.args});
    f.phase = fact ? 2 : 0;
}

static void reset_program(Frame &f) {
    f.parent = f.anchor;
    f.pc = 0;
    f.locals.clear();
    f.stack.clear();
    f.loops.clear();
}

void Runtime::advance(Frame &f, size_t boundary) {
    const auto &d = *f.definition;
    if (f.phase == 1) {
        if (f.pc < d.body.size()) return step(f, d.body[f.pc++], boundary);
        if (d.transient) world.reserve_event();
        else f.anchor = record(f.anchor, "finish", f.name, f.args, f.result);
        reset_program(f);
        f.phase = 2;
        return;
    }
    const auto &rules = f.phase == 0 ? d.before : d.after;
    if (f.rule == rules.size()) {
        ++f.phase;
        f.rule = 0;
        return;
    }
    const auto &r = rules[f.rule];
    if (!f.pc) f.parent = record(f.anchor, "rule", r.name);
    if (f.pc < r.code.size()) return step(f, r.code[f.pc++], boundary);
    reset_program(f);
    ++f.rule;
}

// Resolve the work link while its chain still exists. Only an origin from
// the previous committed prefix can be referenced safely after a rollback.
static void context(const World &world, const Frame &f) {
    auto &d = *diagnostics.last();
    if (d.instruction) return;
    if (!d.operation[0]) label(d.operation,f.name.c_str());
    d.instruction = f.pc;
    if (f.parent > world.journal.size()) return;
    if (auto pos = world.resolving_work(f.parent)) {
        const auto &origin = world.entry(pos);
        if (origin.revision <= d.revision) d.work = world.event(pos);
    }
}

// A veto can also end a direct void command. Never bypass a pending
// resolution's cleanup, an observer, or a mandatory payment or treatment.
static bool can_end_input(const Runtime &rt) {
    const auto &frames = rt.execution.frames;
    const auto &root = rt.world.game->definition(frames.front().name).signature;
    if (root.output != Type::none || (root.kind != "command" && root.kind != "interrupt")) return false;
    return !rt.world.resolving_work(frames.back().parent);
}

// A failed Ability still returns to the caller that owns disposition.

bool Runtime::settle_unavailable(size_t stop) {
    auto &frames = execution.frames;
    if (!unavailable || batching || stop || atomic_failure) return false;
    const bool veto = veto_source != 0;
    for (size_t n = frames.size(); n > 0; --n) {
        auto &ability = frames[n-1];
        // Never leave a half-finished treatment behind by unwinding its outer Ability.
        if (ability.pc && world.current_instruction(ability).mandatory) return false;
        const auto &sig = world.game->definition(ability.name).signature;
        if (veto && ability.phase != 1) return false;
        const bool direct = n == 1;
        if (direct && (!veto || !can_end_input(*this))) return false;
        if (!direct && sig.kind != "ability") continue;
        if (sig.output != Type::none) return false;
        auto &failed = frames.back();
        auto result = world.append({world.revision,failed.parent,actor,veto ? "veto" : "unavailable",failed.name,
                      blocked.reason,veto_source,0,0,failed.args,ability.anchor});
        complete_work(ability.anchor,result,"failed");
        context(world,failed);
        label(diagnostics.last()->policy,veto ? "veto" : "fail");
        if (direct) {
            vetoed = blocked;
            vetoed.status = ST_VETOED;
        }
        veto_source = 0;
        frames.resize(n-1);
        blocked = {};
        unavailable = false;
        return true;
    }
    return false;
}

Number Runtime::run(size_t stop) {
    auto &frames = execution.frames;
    while (frames.size() > stop) {
        check(budget > 0, "execution budget exhausted");
        --budget;
        auto &f = frames.back();
        if (!f.definition) f.definition = &world.game->definition(f.name);
        if (f.phase < 3) {
            try { advance(f,stop); }
            catch (const std::exception &error) {
                diagnostics.fault(error.what());
                context(world,f);
                throw;
            }
            if (blocked.status && !settle_unavailable(stop)) {
                if (stop && denied) return 0;
                if (!unavailable && !atomic_failure) refusal(blocked);
                context(world,frames.back());
                atomic_failure = stop != 0;
                return 0;
            }
            if (vetoed.status) return 0;
            if (execution.request.id) {
                check(!stop, "cannot suspend inside atomic attempt");
                check(!batching && world.suspended.read().size() < 48, "cannot suspend here");
                waiting = true;
                execution.initiator = actor;
                world.suspended.edit().push_back(std::move(execution));
                return 0;
            }
            continue;
        }
        if (!f.definition->transient) {
            if (f.definition->signature.kind == "fact") {
                if (next_member(f)) continue;
            } else complete_work(world.entry(f.anchor).parent,f.anchor,"resolved");
        }
        const Number result = f.result;
        bool push = !f.discard && f.definition->signature.output != Type::none;
        frames.pop_back();
        if (frames.size() == stop) {
            check(!batching, "unclosed batch");
            return result;
        }
        if (push) frames.back().stack.push_back(result);
    }
    throw std::logic_error("empty program");
}
}
