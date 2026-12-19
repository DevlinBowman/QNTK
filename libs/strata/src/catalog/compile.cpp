// Admit operations once and resolve typed argument slots and named calls before execution.
#include "catalog/compiler.hpp"
#include "catalog/error.hpp"

namespace strata {
using admission::Compiler;
void Compiler::indexed(const Name &op, const Name &name, const Name &member) {
    if (op == "lookup_pair") {
        const auto other = game.field(member).type;
        check(other != Type::list, "lookup requires a scalar field");
        expect(other);
    }
    if (op == "lookup" || op == "lookup_pair" || op == "has_value") {
        const auto field = game.field(name).type;
        check(field != Type::list, "lookup requires a scalar field");
        expect(field);
        if (op == "has_value") return push(Type::boolean, Op::has_value, name);
        push(Type::list, op == "lookup" ? Op::lookup : Op::lookup_pair, name);
        if (op == "lookup_pair") code.back().member = member;
        return;
    }
    auto it = game.memberships.find(name);
    check(it != game.memberships.end(), "expected membership field");
    expect(Type::reference);
    if (op == "owners") return push(Type::list, Op::owners, name);
    if (op == "has_member") {
        expect(Type::reference);
        return push(Type::boolean, Op::has_member, name);
    }
    check(!it->second.exclusive.empty(), "expected exclusive membership");
    push(Type::boolean, Op::assigned, it->second.exclusive);
}

void Compiler::previous(const Name &op, const Name &name, const Name &key) {
    const auto &s = game.definition(name).signature;
    if (op == "seen") return push(Type::boolean, Op::seen, name);
    if (op == "last_at") {
        expect(Type::reference);
        return push(game.field(key).type, Op::historical, name);
    }
    if (key.empty()) {
        check(s.output != Type::none, "no result on " + name);
        return push(s.output, Op::last, name, s.params.size());
    }
    size_t i = s.slot(key);
    push(s.params[i].type, Op::last, name, i);
}

void Compiler::binding(const Name &op, const Name &name) {
    if ((op=="local" || op=="assign") && locals.count(name))
        check(!indexes.count(locals.at(name)), "use an event index projection");
    if (op == "let") {
        check(!locals.count(name), "duplicate local " + name);
        locals[identifier(name)] = slots.size();
        slots.push_back(pop());
        return push(Type::none, Op::store, name, slots.size() - 1);
    }
    if (op == "assign") {
        const bool reduce = filters == 1 && name == accumulator;
        check((!filters || reduce) && locals.count(name), "not an assignable local " + name);
        const auto slot = locals.at(name);
        expect(slots.at(slot));
        return push(Type::none, Op::store, name, slot);
    }
    if (op == "local") {
        check(locals.count(name), "unknown local " + name);
        return push(slots[locals.at(name)], Op::local, name, locals.at(name));
    }
    auto i = self.slot(name);
    auto t = self.params[i].type;
    if (op == "amend") {
        check(phase == "before" && !filters, "only before rules can amend");
        expect(t);
        return push(Type::none, Op::amend, name, i);
    }
    push(t, op == "arg" ? Op::arg : Op::original, name, i);
}

void Compiler::effect(const Name &op, const Name &name, Number site) {
    if (op == "set") {
        check(phase != "before", "before rules may only inspect or amend");
        check(self.kind != "query" && !filters && !publishing, "read only query");
        expect(game.field(name).type);
        expect(Type::reference);
        return push(Type::none, Op::write, name);
    }
    const auto &s = game.definition(name).signature;
    check((op == "emit" || op == "publish") == (s.kind == "fact") && s.kind != "interrupt", "incorrect invocation of " + name);
    if (op == "permits") {
        check(s.kind == "procedure", "expected synchronous procedure");
        for (auto i = s.params.rbegin(); i != s.params.rend(); ++i) expect(i->type);
        return push(Type::boolean, Op::permits, name, s.params.size());
    }
    const bool collect = publishing && !filters && op == "emit";
    check(collect || !pure() || (s.kind == "query" && op == "call"), "read only program");
    for (auto i = s.params.rbegin(); i != s.params.rend(); ++i) expect(i->type);
    if (collect || op == "publish" || op == "emit") {
        check(site >= 0, "invalid publication site");
        const auto kind = collect ? Op::collect_fact : op == "publish" ? Op::publish : Op::emit;
        return push(op == "publish" ? Type::event : Type::none, kind, name, s.params.size(), site);
    }
    if (op == "attempt") {
        check(s.kind == "procedure", "expected synchronous procedure");
        return push(Type::boolean, Op::attempt, name, s.params.size());
    }
    if (op == "queue" || op == "enqueue") {
        check(s.kind == "procedure" || s.kind == "ability", "expected queueable definition");
        expect(Type::reference);
        const bool capture = op == "enqueue";
        check(site >= 0, "invalid queue site");
        return push(capture ? Type::event : Type::none, capture ? Op::enqueue : Op::queue,
                    name, s.params.size(), site);
    }
    // A direct call can identify a use in its caller's frozen declaration.
    // The site is evidence only and never participates in dispatch.
    check(site >= 0, "invalid call site");
    push(s.output, Op::invoke, name, s.params.size(), site);
}


// When a target is replaced, type-check it against the operation that
// supplies the copy. The old reference may no longer be a live entity.
void Compiler::copy_from(Op op, const Name &name, const Name &member) {
    check(!pure(),"read only program");
    check(name.empty() == member.empty(),"expected operation and parameter");
    size_t override_slot = 0;
    if (!name.empty()) {
        const auto &signature = game.definition(name).signature;
        check(signature.kind == "procedure" || signature.kind == "ability","expected queueable definition");
        override_slot = signature.slot(member) + 1;
        expect(signature.params[override_slot-1].type);
    }
    expect(Type::reference);
    expect(Type::event);
    push(Type::event,op,name,override_slot);
}

// An addressed edit accepts the same operands as its top-of-stack form plus an event first.
void Compiler::addressed(const Name &op, const Name &name, const Name &member) {
    Type extra = Type::none;
    if (op == "retarget") {
        const auto &signature = game.definition(name).signature;
        extra = signature.params.at(signature.slot(member)).type;
    }
    if (op == "handoff" || op == "withdraw") extra = Type::reference;
    if (extra != Type::none) expect(extra);
    expect(Type::event);
    if (extra != Type::none) stack.push_back(extra);
    if (op == "retarget") evidence(op,name,member);
    else if (op == "pending" || op == "rewrite" || op == "matching") suspended(op,name,member);
    else {
        check(op == "owner" || op == "withdraw" || op == "handoff" || op == "copy" || op == "resolve" || op == "cancel",
              "unknown pending instruction");
        builtin(op,name,member);
    }
    code.back().value = 1;
    if (op == "copy") stack.push_back(Type::event);
    if (op == "withdraw") stack.push_back(Type::integer);
}

void Compiler::suspended(const Name &op, const Name &name, const Name &member) {
    const auto &s = game.definition(name).signature;
    check(s.kind == "procedure" || s.kind == "ability", "expected queueable definition");
    if (op == "matching") return push(Type::boolean, Op::matching, name);
    if (op == "pending") {
        auto slot = s.slot(member);
        return push(s.params[slot].type, Op::pending, name, slot);
    }
    const auto &next = game.definition(member).signature;
    check(!pure(),"incompatible replacement");
    s.check_replacement(next);
    push(Type::none, Op::rewrite, name);
    code.back().member = member;
}

Program compile(const Game &game, const Signature &s, const Name &phase, const Name &owner,
                const st_code *tokens, uint32_t n) {
    check(tokens && n > 0 && n <= 4096, "expected 1..4096 instructions");
    Compiler compiler(game, s, phase);
    for (uint32_t i = 0; i < n; ++i) {
        try { compiler.parse(tokens[i]); }
        catch (const std::invalid_argument &e) {
            const auto *detail = dynamic_cast<const CatalogError *>(&e);
            auto message = owner + " token " + std::to_string(i + 1) + ": " + e.what();
            throw CatalogError(detail ? detail->code : "compile.invalid",
                               detail ? detail->dependency : Name{},message,i+1);
        }
    }
    check(compiler.blocks.empty() && compiler.stack.empty(), "unfinished branch or unused values");
    check(phase != "body" || compiler.finished, "body requires a return");
    return std::move(compiler.code);
}
}

namespace strata::admission {
void Compiler::route(const Name &op, const Name &family) {
    auto found = game.routes.find(family);
    if (found == game.routes.end() || found->second.empty())
        throw CatalogError("compile.unknown_route",family,"unknown route family " + family);
    if (op == "routed") {
        expect(Type::integer);
        return push(Type::boolean, Op::routed, family);
    }
    const auto &s = game.definition(found->second.begin()->second).signature;
    bool enqueue = op == "enqueue_by";
    check(!pure() || s.kind == "query", "read only program");
    check(!enqueue || s.kind != "query", "cannot enqueue query");
    for (auto i = s.params.rbegin(); i != s.params.rend(); ++i) expect(i->type);
    if (enqueue) expect(Type::reference);
    check(!stack.empty(),"missing operand");
    const auto key=stack.back();
    expect(Type::integer);
    push(enqueue ? Type::event : s.output, enqueue ? Op::enqueue_by : Op::dispatch, family, s.params.size());
    code.back().fixed_route=key.literal;
    code.back().route_key=key.value;
}
}
