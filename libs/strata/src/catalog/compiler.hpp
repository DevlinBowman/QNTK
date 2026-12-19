// Type-check postfix declarations once. Resolve parameters, lexical locals and forward branches before play.
#pragma once
#include "catalog/instructions.hpp"

namespace strata {
namespace admission {
// Retain literal operands across nested expressions without evaluating code.
struct Operand {
    Type type;
    bool literal=false;
    Number value=0;
    Operand(Type t) : type(t) {}
};
using Stack = std::vector<Operand>;
struct Block {
    size_t jump;
    std::map<Name, size_t> locals;
    Stack baseline;
    bool event_items = false;
};

struct Compiler {
    const Game &game;
    const Signature &self;
    Name phase;
    Program code;
    Stack stack;
    std::vector<Type> slots;
    std::map<size_t,std::vector<Type>> indexes;
    std::map<Name, size_t> locals;
    std::vector<Block> blocks;
    bool finished = false, admitted = false;
    size_t exclusive_depth = 0, mandatory_depth = 0, atomic_depth = 0;

    Compiler(const Game &g, const Signature &s, Name p) : game(g), self(s), phase(p) {}

    Type pop() {
        check(!stack.empty(), "missing operand");
        Type t = stack.back().type;
        stack.pop_back();
        return t;
    }

    void expect(Type t) { check(pop() == t, "operand type mismatch"); }

    void push(Type t, Op op, Name name = {}, size_t slot = 0, Number value = 0) {
        code.emplace_back(op, name, value, slot);
        code.back().conditional = !blocks.empty();
        code.back().exclusive = exclusive_depth != 0;
        code.back().mandatory = mandatory_depth != 0;
        code.back().atomic = atomic_depth != 0;
        if (t==Type::none) return;
        stack.emplace_back(t);
        if (op==Op::literal && t==Type::integer) {
            stack.back().literal=true;
            stack.back().value=value;
        }
    }

    void measure(const Name &,const Name &);
    void route(const Name &, const Name &);
    void indexed(const Name &, const Name &, const Name &);
    void keyed_history(const Name &, const Name &, const Name &);
    void previous(const Name &, const Name &, const Name &);
    void binding(const Name &, const Name &);
    void suspended(const Name &, const Name &, const Name &);
    void copy_from(Op, const Name &, const Name &);
    void addressed(const Name &, const Name &, const Name &);
    void effect(const Name &, const Name &, Number);
    void block_input(const Name &, const Name &, bool);
    void block(const Name &op, const Name &name, const Name &member);
    void provided(const Name &);
    void close();
    void close_index(Block);
    void project_group(const Name &, const Name &, const Name &, Number);
    void takeback(const Name &,const Name &,Number);
    void event_argument(const Name &, const Name &, const Name &);
    void evidence(const Name &op, const Name &name, const Name &member);
    bool pure() const { return self.kind == "query" || phase == "before" || in_batch || publishing || filters; }
    bool in_batch = false, publishing = false;
    size_t filters = 0;
    Name accumulator;

    void builtin(const Name &op, const Name &name, const Name &member) {
        const auto &ops = builtins();
        check(ops.count(op), "unknown instruction " + op);
        const auto &b = ops.at(op);
        if (b.op == Op::cancel)
            check(name.empty() || name == "expired" || name == "terminated","invalid cancellation policy");
        if (b.op == Op::packet_anchor)
            check(phase == "body" && self.kind != "interrupt", "packet anchor requires an operation body");
        if (b.op == Op::disposition)
            check(phase == "body" && self.kind == "procedure" &&
                  (name == "failed" || name == "invalidated"),"invalid resolution disposition");
        if (b.op == Op::work_is) {
            static const std::set<Name> states{"pending","resolving","suspended","resolved","withdrawn",
                "cancelled","expired","terminated","failed","invalidated"};
            check(states.count(name),"unknown work status");
        }
        if (b.op == Op::work_items)
            check(name.empty() || name=="newest" || name=="oldest","invalid work order");
        if (b.access == Access::interrupt)
            check(self.kind == "interrupt" && phase == "body" && !pure(), "requires interrupt");
        if (b.access == Access::change) check(!pure() || (phase == "before" && !filters && b.op == Op::deny), "read only program");
        if (b.access == Access::ask) {
            check(!publishing && !in_batch && !filters && self.kind != "query", "cannot suspend here");
            identifier(name);
            check(member.empty() || member=="forced","unknown input policy");
        }
        for (auto it = b.operands.rbegin(); it != b.operands.rend(); ++it) expect(*it);
        push(b.output, b.op, name);
        if (b.access == Access::ask) code.back().member = member;
    }

    void control(const Name &op, const Name &name, const Name &member) {
        if (op == "admitted") {
            check(self.kind == "procedure" && phase == "body" && blocks.empty() && stack.empty() &&
                  !admitted, "expected one proposal boundary at procedure level");
            admitted = true;
            return push(Type::none, Op::admitted);
        }
        if (op == "veto") {
            check(!pure() && phase == "body" && !mandatory_depth, "veto requires an interruptible body");
            check(!name.empty(), "missing veto reason");
            expect(Type::identity);
            return push(Type::none, Op::veto, name);
        }
        if (op != "return") {
            const bool test = op == "test";
            const bool available = op == "available";
            check(!available || !pure(), "read only program");
            check(!test || self.kind == "query", "test requires a query");
            expect(Type::boolean);
            size_t slot = member.empty() ? 0 : self.slot(member);
            if (!member.empty()) {
                const auto t = self.params[slot].type;
                check(t != Type::list, "expected scalar feedback parameter");
            }
            const auto guard = available ? Op::available : Op::guard;
            push(test ? Type::boolean : Type::none, test ? Op::test : guard, name, slot);
            code.back().member = member;
            return;
        }
        check(phase == "body" && blocks.empty(), "return outside operation body");
        if (self.output != Type::none) expect(self.output);
        finished = true;
        push(Type::none, Op::finish);
    }

    void selection(const Name &op, Number count) {
        if (op != "within_limits") {
            check(count > 0, "expected at least one selection pool");
            for (Number index = 0; index < count; ++index) {
                if (op != "distinct_options") expect(Type::integer);
                expect(Type::list);
            }
            expect(Type::list);
            if (op == "can_reserve") return push(Type::boolean, Op::can_reserve, {}, size_t(count));
            const auto code = op == "distinct_options" ? Op::distinct_options : Op::selection_options;
            return push(Type::list, code, {}, size_t(count));
        }
        check(count > 0, "expected at least one capacity claim");
        for (Number index = 0; index < count; ++index) {
            expect(Type::integer);
            expect(Type::integer);
            expect(Type::reference);
        }
        push(Type::boolean, Op::within_limits, {}, size_t(count));
    }

    void read_value(const Name &op, const Name &name, const Name &member) {
        if (op == "unique_by") {
            check(game.field(name).type != Type::list, "unique_by requires a scalar field");
            expect(Type::list);
            return push(Type::list, Op::unique_by, name);
        }
        if (op == "get") {
            expect(Type::reference);
            return push(game.field(name).type, Op::get, name);
        }
        previous(op, name, member);
        code.back().member = member;
    }

    void equality() {
        const auto operand = pop();
        expect(operand);
        push(Type::boolean, Op::equal, {}, 0, collection_type(operand));
    }

    void ranked_work(const Name &name, Number tie) {
        check(phase == "body" && self.kind == "query" && game.ranks.count(self.name),
              "missing resolution ranks");
        check(tie == 0 || tie == 1, "invalid resolution tie");
        expect(Type::event);
        push(Type::event,Op::ranked_work,identifier(name),0,tie);
    }

    void parse(const st_code &token) {
        check(!finished, "instruction after return");
        Name op = token.op ? token.op : "";
        Name name = token.name ? token.name : "";
        Name member = token.member ? token.member : "";
        if (self.kind == "ability") check_ability_instruction(game,op,name);
        if (op == "int" || op == "bool" || op == "ref") {
            game.validate(type(op), token.value);
            return push(type(op), Op::literal, {}, 0, token.value);
        }
        if (op == "arg" || op == "original" || op == "amend" || op == "local" || op == "let" || op == "assign")
            return binding(op, name);
        if (op == "mandatory" || op == "atomic" || op == "exclusive" || op == "if" || op == "and_then" || op == "any" || op == "stabilize" || op == "times" || op == "each" || op == "filter" || op == "map_refs" || op == "flat_refs" || op == "scan" || op == "batch" || op == "publication" || op == "events" || op == "results" || op == "collect_events" || op == "index_events")
            return block(op, name, member);
        if (op == "group_heads" || op == "group_key" || op == "group_members")
            return project_group(op,name,member,token.value);
        if (op == "packet") {
            check(phase=="body" && !pure(),"invalid packet boundary");
            blocks.push_back({code.size(),{},{}});
            return push(Type::none,Op::packet,name);
        }
        if (op == "provided") return provided(name);
        if (op == "end") return close();
        if (op == "count" && !stack.empty() && stack.back().type == Type::event_list) {
            pop();
            return push(Type::integer,Op::count);
        }
        if (op == "ranked_work") return ranked_work(name,token.value);
        if (op == "measure") return measure(name,member);
        if (op == "eq") return equality();
        if (op == "copy_resolved") return copy_from(Op::copy_resolved,name,member);
        if (op == "copy_cancelled") return copy_from(Op::copy_cancelled,name,member);
        if (op == "copy_pending") return copy_from(Op::copy_pending,name,member);
        if (op == "rewrite" || op == "pending" || op == "matching") return suspended(op, name, member);
        if (op == "within_limits" || op == "distinct_options" || op == "selection_options" || op == "can_reserve")
            return selection(op,token.value);
        if (op == "history_by" || op == "events_by" || op == "count_by" || op == "is_event" || op == "changed" || op == "outcomes")
            return keyed_history(op,name,member);
        if (op == "takeback") return takeback(name,member,token.value);
        if (op == "retract" || op == "ancestor" || op == "event_result" || op == "again" ||
            op == "retarget" || op == "event_arg" || op == "history" || op == "history_through" || op == "existed" || op == "at" || op == "event_count")
            return evidence(op, name, member);
        if (op == "owners" || op == "assigned" || op == "has_member" ||
            op == "lookup" || op == "lookup_pair" || op == "has_value")
            return indexed(op,name,member);
        if (op == "routed" || op == "dispatch" || op == "enqueue_by") return route(op,name);
        if (op == "get" || op == "unique_by" || op == "seen" || op == "last" || op == "last_at")
            return read_value(op,name,member);
        if (op == "drop") { pop(); return push(Type::none, Op::drop); }
        if (op != "work_at" && op.size()>3 && op.compare(op.size()-3,3,"_at")==0) return addressed(op.substr(0,op.size()-3),name,member);
        if (op == "permits" || op == "enqueue" || op == "attempt" || op == "queue" || op == "call" || op == "emit" || op == "publish" || op == "set") return effect(op, name, token.value);
        if (op == "require" || op == "available" || op == "return" || op == "test" || op == "veto" || op == "admitted") return control(op, name, member);
        builtin(op, name, member);
    }
};
}
}
