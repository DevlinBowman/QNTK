// One rollback scope protects a whole input or a nested attempt. Only touched fields and memberships need undo records.
#include "runtime/world.hpp"
#include <utility>

namespace strata {
namespace {
class Transaction {
    Runtime &rt;
    State control;
    Edits::Mark mark;
    const size_t rows, lists;
    bool committed = false;
public:
    explicit Transaction(Runtime &runtime)
        : rt(runtime), control(rt.world), mark(rt.edits.mark()),
          rows(rt.world.journal.size()), lists(rt.world.lists.size()) {}

    void commit() { committed = true; }

    ~Transaction() {
        if (committed) return;
        auto &world = rt.world;
        rt.edits.rewind(world,mark);
        while (world.lists.size() > lists) world.lists.pop_back();
        world.truncate(rows);
        static_cast<State &>(world) = std::move(control);
    }
};

void answer(Runtime &rt, const Input &input) {
    auto &paused = rt.world.suspended.edit();
    if (paused.empty()) invalid_input("input.request","unavailable request");
    const auto &q = paused.back().request;
    if (!q.id || q.id != input.answer || q.chooser != input.actor) invalid_input("input.request","unavailable request");
    rt.respond(paused.back(),input.args,false);
    rt.execution = std::move(paused.back());
    paused.pop_back();
    rt.actor = rt.execution.initiator;
}

void start(Runtime &rt, const Input &in) {
    rt.world.game->check_root(in.name);
    const auto &s = rt.world.game->definition(in.name).signature;
    const auto pending = rt.world.suspended.read().empty() ? 0 : rt.world.suspended.read().back().request.id;
    if (s.kind != (pending ? "interrupt" : "command")) invalid_input("input.command","unavailable command");
    if (pending && rt.world.protected_choice()) {
        st_verdict signal{ST_BLOCKED,0,s.name.c_str(),"exclusive choice",nullptr,0,0};
        refusal(signal);
        throw Rejection(signal);
    }
    rt.enter(in.name, in.args, pending);
}
}

Number apply_input(World &world, Position expected, const Input &input, Report report) {
    if (expected != world.revision) invalid_input("input.stale","stale revision");
    if (!world.live.count(input.actor)) {
        diagnostics.add("input","input.actor","admission","unknown actor");
        world.validate(Type::reference,input.actor);
    }
    Runtime rt{world, input.actor};
    Transaction tx(rt);
    const auto prefix=world.collection_prefix();
    ++world.revision;
    if (input.answer) answer(rt, input);
    else start(rt, input);
    const auto result = rt.run();
    if (rt.blocked.status) {
        if (!report.out) throw Rejection(rt.blocked);
        *report.out = rt.blocked;
        return 0;
    }
    if (report.out) {
        if (rt.vetoed.status) *report.out = rt.vetoed;
        else report.out->status = rt.waiting ? ST_WAITING : ST_ALLOWED;
    }
    if (!report.preview) {
        world.commit_input(input,prefix);
        tx.commit();
    }
    return result;
}

// Test the actual synchronous procedure inside the caller's rollback boundary.
// Keep caller depth and bound the work of both a single trial and the whole search.
static bool permits(Runtime &rt, Position parent, const Name &name, Args args) {
    Transaction tx(rt);
    auto reports = diagnostics.mark();
    const auto boundary = rt.execution.frames.size();
    auto staged = std::move(rt.staged);
    auto batch = std::move(rt.batch);
    const bool batching = std::exchange(rt.batching, false);
    rt.staged.clear();
    rt.batch.clear();
    const bool outer = !std::exchange(rt.probing,true);
    const auto remaining = rt.budget;
    const auto allowance = std::min(rt.probe_steps, Runtime::steps);
    if (outer) rt.budget = allowance;
    rt.enter(name, std::move(args), parent, true);
    rt.run(boundary);
    if (outer) {
        rt.probe_steps -= allowance - rt.budget;
        rt.budget = remaining;
        rt.probing = false;
    }
    const bool allowed = !rt.blocked.status;
    rt.execution.frames.resize(boundary);
    rt.staged = std::move(staged);
    rt.batch = std::move(batch);
    rt.batching = batching;
    rt.blocked = {};
    rt.atomic_failure = rt.denied = rt.unavailable = false;
    rt.veto_source = 0;
    diagnostics.rewind(reports);
    return allowed;
}

// Only an explicit denial is recoverable inside an attempt. A failed guard stops the whole input.
void Runtime::attempt(Frame &f, const Instruction &i) {
    check(f.stack.size() >= i.slot, "attempt stack underflow");
    const auto first = f.stack.end() - i.slot;
    Args args(first, f.stack.end());
    f.stack.erase(first, f.stack.end());
    if (i.op == Op::permits) {
        const bool allowed = permits(*this, f.parent, i.name, std::move(args));
        f.stack.push_back(allowed);
        return;
    }
    auto parent = record(f.parent, "attempt", i.name, args);
    const size_t boundary = execution.frames.size();
    {
        Transaction tx(*this);
        const auto reports = diagnostics.mark();
        enter(i.name, args, parent, true);
        run(boundary);
        if (!blocked.status) {
            tx.commit();
            f.stack.push_back(1);
            return;
        }
        if (!denied) return;
        // Only a caught denial resumes the caller. Its journal row survives,
        // but provisional choices cannot be reported as the caller's own.
        diagnostics.rewind(reports);
    }
    while (execution.frames.size() > boundary) execution.frames.pop_back();
    world.append({world.revision,parent,actor,"denied",i.name,blocked.reason,0,0,0,args});
    blocked = {};
    denied = false;
    f.stack.push_back(0);
}
}
