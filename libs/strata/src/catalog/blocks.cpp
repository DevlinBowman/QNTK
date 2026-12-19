// Lexical scopes preserve the operand prefix around queries. Forward jumps skip empty loops and false conditions.
#include "catalog/compiler.hpp"

namespace strata::admission {
void Compiler::block_input(const Name &op, const Name &name, bool journal) {
    if (op == "mandatory" || op == "atomic") {
        check(!pure(), "mandatory scope requires a mutable program");
        ++mandatory_depth;
        if (op == "atomic") ++atomic_depth;
    } else if (op == "exclusive") {
        check(!pure(), "exclusive scope requires a mutable program");
        ++exclusive_depth;
    } else if (op == "publication") {
        check(!pure(), "invalid publication");
        publishing = true;
    } else if (op == "batch") {
        check(!pure() && stack.empty(), "invalid batch");
        in_batch = true;
    } else if (op == "if" || op == "and_then") expect(Type::boolean);
    else if (op == "stabilize") {
        check(!pure(), "stabilization requires a mutable program");
        expect(Type::integer);
    } else if (op == "times") expect(Type::integer);
    else if (journal) {
        const auto &signature = game.definition(name).signature;
        check(op != "results" || signature.kind != "fact", "facts have no call results");
        expect(Type::event);
        expect(Type::event);
    } else expect(Type::list);
}

void Compiler::block(const Name &op, const Name &name, const Name &member) {
    const bool journal = op == "events" || op == "results";
    const bool collecting = op == "any" || op == "filter" || op == "scan" || op == "map_refs" || op == "flat_refs" || op == "index_events";
    const bool collection = op == "each" || op == "collect_events" || collecting;
    const bool events = collection && !stack.empty() && stack.back().type == Type::event_list;
    if (op == "index_events") check(events,"expected event collection");
    if (events) pop();
    else block_input(op,name,journal);
    // A scan uses the native filter collector. Only its named local may
    // change, and nested predicates remain completely read-only.
    if (op == "scan") {
        check(!filters && locals.count(member), "expected an enclosing accumulator");
        accumulator = member;
    }
    if (collecting || op == "and_then") ++filters;
    blocks.push_back({code.size(), locals, stack, events});
    stack.clear();
    if (op == "mandatory") return push(Type::none, Op::mandatory);
    if (op == "atomic") return push(Type::none, Op::atomic);
    if (op == "exclusive") return push(Type::none, Op::exclusive);
    if (op == "publication") return push(Type::none, Op::publication);
    if (op == "stabilize") return push(Type::none, Op::stabilize);
    if (op == "times") return push(Type::none, Op::times);
    if (op == "and_then") return push(Type::none, Op::and_then);
    if (op == "if") return push(Type::none, Op::branch);
    if (op == "batch") return push(Type::none, Op::batch);
    const auto &key = journal ? member : name;
    check(!locals.count(key), "duplicate iterator " + key);
    locals[identifier(key)] = slots.size();
    slots.push_back(journal || events ? Type::event : Type::reference);
    auto loop = op == "each" ? Op::each : Op::filter;
    if (op == "collect_events") loop = Op::collect_events;
    if (op == "index_events") loop = Op::index_events;
    if (op == "map_refs") loop = Op::map_refs;
    if (op == "any") loop = Op::any;
    if (op == "flat_refs") {
        check(member.empty() || member == "distinct", "invalid flatten mode");
        loop = member.empty() ? Op::flat_refs : Op::gather_refs;
    }
    if (journal) loop = op == "results" ? Op::results : Op::events;
    push(Type::none, loop, name, 0, Number(slots.size() - 1));
    if (op == "index_events") code.back().member = identifier(member);
}

// A declined request jumps past the binding and its entire lexical scope.
// Only the provided branch can use a value, including a legitimate zero.
void Compiler::provided(const Name &key) {
    check(!code.empty() && code.back().asks(), "provided requires a direct question");
    check(code.back().member.empty(), "an optional answer cannot be forced");
    const auto question = code.size() - 1;
    auto outer = locals;
    binding("let",key);
    blocks.push_back({question,std::move(outer),stack});
    stack.clear();
}

void Compiler::close() {
    check(!blocks.empty(), "unbalanced branch");
    auto b = std::move(blocks.back());
    blocks.pop_back();
    auto op = code.at(b.jump).op;
    // Attribution does not introduce a lexical scope or consume operands.
    if (op == Op::packet) return push(Type::none,Op::packet_end);
    if (op == Op::index_events) return close_index(std::move(b));
    if (op == Op::mandatory || op == Op::atomic) --mandatory_depth;
    if (op == Op::atomic) --atomic_depth;
    if (op == Op::exclusive) --exclusive_depth;
    if (op == Op::stabilize) expect(Type::boolean);
    // Like each, the body inherits the enclosing permissions and may suspend.
    // Each completed iteration contributes exactly one typed event collection.
    if (op == Op::collect_events) expect(Type::event_list);
    const bool flatten = op == Op::flat_refs || op == Op::gather_refs;
    const bool collect = flatten || op == Op::map_refs || op == Op::filter || op == Op::any;
    if (collect || op == Op::and_then) {
        if (!--filters) accumulator.clear();
        if (flatten) expect(Type::list);
        else expect(op == Op::map_refs ? Type::reference : Type::boolean);
    }
    check(stack.empty(), "unbalanced branch");
    stack = std::move(b.baseline);
    locals = std::move(b.locals);
    if (op == Op::and_then) stack.push_back(Type::boolean);
    if (op == Op::collect_events)
        push(Type::event_list, Op::collect, {}, b.jump + 1, static_cast<Number>(op));
    if (collect) {
        auto type = op == Op::filter && b.event_items ? Type::event_list : Type::list;
        if (op == Op::any) type = Type::boolean;
        push(type, Op::collect, {}, b.jump + 1, static_cast<Number>(op));
    }
    if (op == Op::events || op == Op::results) push(Type::none, Op::next_event, {}, b.jump + 1);
    if (op == Op::stabilize) push(Type::none, Op::recheck, {}, b.jump + 1);
    if (op == Op::times) push(Type::none, Op::next_time, {}, b.jump + 1);
    if (op == Op::each) push(Type::none, Op::next, {}, b.jump + 1);
    if (op == Op::publication) {
        publishing = false;
        push(Type::event, Op::release);
    }
    if (op == Op::batch) {
        in_batch = false;
        push(Type::none, Op::flush);
    }
    code[b.jump].slot = code.size();
}

void Compiler::keyed_history(const Name &op, const Name &name, const Name &member) {
    if (op == "changed") {
        game.field(name);
        expect(Type::event);
        return push(Type::list, Op::changed, name);
    }
    const auto &signature = game.definition(name).signature;
    if (op == "outcomes") {
        check(signature.kind == "fact", "outcomes requires a fact");
        const auto key = signature.outcome_key(member);
        expect(Type::event);
        return push(Type::event_list, Op::outcomes, name, key);
    }
    if (op == "is_event") {
        expect(Type::event);
        return push(Type::boolean, Op::is_event, name);
    }
    const auto slot = signature.slot(member);
    const auto key = signature.params[slot].type;
    check(!collection_type(key), "history key must be scalar");
    if (op == "events_by") {
        expect(Type::event);
        expect(Type::event);
        expect(key);
        push(Type::event_list, Op::events_by, name, slot);
        code.back().member = member;
        return;
    }
    const bool count = op == "count_by";
    expect(count ? Type::event : Type::integer);
    expect(key);
    push(count ? Type::integer : Type::event, count ? Op::count_by : Op::history_by, name, slot);
    code.back().member = member;
}

void Compiler::evidence(const Name &op, const Name &name, const Name &member) {
    if (op == "at" || op == "existed") {
        auto t = pop();
        check(t == Type::reference || t == Type::identity, "expected reference or identity");
        expect(Type::event);
        if (op == "existed") return push(Type::boolean, Op::existed);
        return push(game.field(name).type, Op::at_position, name);
    }
    const auto &s = game.definition(name).signature;
    if (op == "history") {
        expect(Type::integer);
        return push(Type::event, Op::history, name);
    }
    if (op == "history_through") {
        expect(Type::event);
        return push(Type::event, Op::history_through, name);
    }
    if (op == "event_count") {
        expect(Type::event);
        return push(Type::integer, Op::event_count, name);
    }
    if (op == "retract") {
        check(!pure() && phase == "body" && self.kind == "command" && self.output == Type::none
            && s.kind == "command", "retraction requires a void command");
        expect(Type::event);
        return push(Type::none, Op::retract, name);
    }
    if (op == "again") {
        check(!pure() && s.kind == "procedure", "expected repeatable procedure");
        expect(Type::event);
        return push(Type::none, Op::again, name);
    }
    if (op == "ancestor") {
        expect(Type::event);
        return push(Type::event, Op::ancestor, name);
    }
    if (op == "event_result") {
        check(s.output != Type::none, "no result on " + name);
        expect(Type::event);
        return push(s.output, Op::event_result, name);
    }
    event_argument(op,name,member);
}

void Compiler::event_argument(const Name &op, const Name &name, const Name &member) {
    const auto &s = game.definition(name).signature;
    const auto slot = s.slot(member);
    const Type t = s.params[slot].type;
    if (op == "retarget") {
        check(!pure() && (s.kind == "procedure" || s.kind == "ability"), "invalid pending amendment");
        expect(t);
        push(Type::none, Op::retarget, name, slot);
    } else {
        expect(Type::event);
        push(t, Op::event_arg, name, slot);
    }
    code.back().member = member;
}
}
