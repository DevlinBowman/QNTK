// Dispatch one admitted instruction. Advancing a frame never depends on a native call stack surviving suspension.
#include "runtime/world.hpp"

namespace strata {
st_verdict Runtime::rejection(const Frame &f, const Instruction &i) const {
    const auto &sig = f.definition->signature;
    st_verdict result{ST_BLOCKED,0,sig.name.c_str(),i.name.c_str(),nullptr,0,0};
    if (!i.member.empty()) {
        result.parameter = i.member.c_str();
        result.requested = f.original.at(i.slot);
        result.effective = f.args.at(i.slot);
        // A refusal rolls back tentative rows. Never return handles that could later alias new work.
        if (sig.params[i.slot].type == Type::event) {
            if (world.position(result.requested) > initial_rows) result.requested = 0;
            if (world.position(result.effective) > initial_rows) result.effective = 0;
        }
    }
    return result;
}

// Count down in the existing resumable loop state. The count is evaluated
// once and no synthetic collection is allocated for a numeric repetition.
static void counted(Frame &f, const Instruction &i) {
    if (i.op == Op::times || i.op == Op::stabilize) {
        auto count = take(f.stack);
        check(count >= 0 && count <= 65536, "repetition count outside [0, 65536]");
        check(count || i.op != Op::stabilize, "empty stabilization budget");
        if (!count) f.pc = i.slot;
        else f.loops.push_back({0,count,0,{}});
        return;
    }
    check(!f.loops.empty() && f.loops.back().index > 0, "invalid repetition");
    if (i.op == Op::recheck) {
        if (!take(f.stack)) {
            f.loops.pop_back();
            return;
        }
        check(f.loops.back().index > 1, "stabilization budget exhausted");
    }
    if (--f.loops.back().index) f.pc = i.slot;
    else f.loops.pop_back();
}

// Complete active void Ability bodies on their next dispatch. Keep the current
// operation, normal finish rows and after rules, and never cross an attempt.
static void finish_abilities(Runtime &rt, size_t boundary) {
    auto &frames = rt.execution.frames;
    for (size_t j = frames.size(); j > boundary; --j) {
        auto &caller = frames[j-1];
        if (caller.phase != 1) continue;
        const auto &def = rt.world.game->definition(caller.name);
        if (def.signature.kind == "ability" && def.signature.output == Type::none)
            caller.pc = def.body.size();
    }
}

static void require_available(Runtime &rt, Frame &f, const Instruction &i) {
    if (take(f.stack)) return;
    rt.blocked = rt.rejection(f,i);
    refusal(rt.blocked,true);
    rt.unavailable = true;
}

// A veto preserves the winning intervention when its enclosing scope can
// settle. The source is an identity so a spent registration may retire.
static void veto_action(Runtime &rt, Frame &f, const Instruction &i) {
    auto source = take(f.stack);
    rt.world.validate(Type::identity,source);
    rt.blocked = rt.rejection(f,i);
    rt.unavailable = true;
    rt.veto_source = source;
    auto &d = diagnostics.add("intervention","action.vetoed","execute",i.name.c_str());
    d.subject = source;
    label(d.operation,f.name.c_str());
}

// These operations only change the current frame, including the false
// operand that a short-circuited conjunction must leave for its caller.
static void local_step(Frame &f, const Instruction &i) {
    auto &s = f.stack;
    switch (i.op) {
    case Op::store: store_local(f.locals, i.slot, take(s)); break;
    case Op::drop: take(s); break;
    case Op::finish: if (!s.empty()) f.result = take(s); break;
    case Op::and_then: case Op::branch:
        if (!take(s)) {
            if (i.op == Op::and_then) s.push_back(false);
            f.pc = i.slot;
        }
        break;
    default: throw std::logic_error("invalid local instruction");
    }
}

static void write_field(Runtime &rt, Frame &f, const Instruction &i) {
    const auto value = take(f.stack);
    const auto subject = take(f.stack);
    rt.write(f.parent,subject,i.name,value);
}

void Runtime::step(Frame &f, const Instruction &i, size_t boundary) {
    auto &s = f.stack;
    switch (i.op) {
    case Op::disposition: disposition(f,i); break;
    case Op::finish_abilities: finish_abilities(*this,boundary); break;
    case Op::deny: denied = true; blocked = rejection(f,i); break;
    case Op::retract: retract(f, i); break;
    case Op::again: repeat(f, i); break;
    case Op::permits: case Op::attempt: attempt(f, i); break;
    case Op::ranked_work: ranked_work(f,i); break;
    case Op::matching: case Op::rewrite: case Op::pending: work(f, i); break;
    case Op::require_pool: case Op::report_choice: choice_requirement(f,i); break;
    case Op::admitted: record(f.anchor,"admitted",f.name,f.args); break;
    case Op::veto: veto_action(*this,f,i); break;
    case Op::available: require_available(*this,f,i); break;
    case Op::guard: if (!take(s)) blocked = rejection(f,i); break;
    case Op::test:
        if (!s.back() && !feedback.status && execution.frames.size() == 1) feedback = rejection(f,i);
        break;
    case Op::and_then: case Op::branch: case Op::store:
    case Op::drop: case Op::finish: local_step(f,i); break;
    case Op::amend: amend(f, i, take(s)); break;
    case Op::packet:
        f.parent = world.append({world.revision,f.parent,actor,"packet",f.name,i.name,0,Number(f.pc)});
        break;
    case Op::packet_end: f.parent = world.entry(f.parent).parent; break;
    case Op::write: write_field(*this,f,i); break;
    case Op::mandatory: case Op::atomic: case Op::exclusive: case Op::publication: break;
    case Op::release: release(f); break;
    case Op::collect_fact: case Op::invoke: case Op::emit: case Op::publish: invoke(f,i); break;
    case Op::batch: batching = true; break;
    case Op::flush: flush(f.parent); break;
    case Op::create: case Op::retire: lifecycle(f, i); break;
    case Op::stabilize: case Op::recheck:
    case Op::times: case Op::next_time: counted(f,i); break;
    case Op::events: case Op::results: case Op::next_event: events(f, i); break;
    case Op::index_events: case Op::index_next:
    case Op::any: case Op::gather_refs: case Op::collect_events:
    case Op::each: case Op::map_refs: case Op::flat_refs: case Op::filter: case Op::next: case Op::collect: iterate(f, i); break;
    case Op::request_event: case Op::request_work: case Op::offer_for: case Op::offer_event_for:
    case Op::offer_event: case Op::offer: case Op::choose: case Op::prompt: case Op::transfer: case Op::chooser: interact(f, i); break;
    case Op::linked_work: case Op::linked_source:
    case Op::link: case Op::linked: case Op::withdraw: associations(f, i); break;
    case Op::dispatch: case Op::enqueue_by: dispatch(f,i); break;
    case Op::copy_cancelled: case Op::copy_pending: case Op::copy_resolved: copy_from(f,i); break;
    case Op::enqueue: case Op::queue: enqueue(f,i); break;
    case Op::has_work: case Op::work_at: case Op::resolve: case Op::cancel: case Op::copy: case Op::retarget:
    case Op::queued: case Op::owner: case Op::handoff: work(f, i); break;
    default: s.push_back(evaluate(f, i));
    }
}
}
