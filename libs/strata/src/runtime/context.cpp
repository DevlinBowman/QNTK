// Resolve gameplay identity from execution parents. An interrupt or a nested chain starts its
// own scope even though its causal history can still lead back to the original action.
#include "runtime/world.hpp"

namespace strata {
Number World::group_member(Position group, uint32_t ordinal) const {
    const auto &header = entry(group);
    check(header.kind == "publication" && header.after > 0, "expected publication");
    check(ordinal && ordinal <= uint32_t(header.after), "invalid publication ordinal");
    const auto &row = entry(group+ordinal);
    check(row.kind == "fact" && row.parent == group, "invalid publication member");
    return event(group+ordinal);
}

static void membership(const World &w, Position pos, st_context &out) {
    const auto &row = w.entry(pos);
    auto group = pos;
    if (row.kind == "fact" && row.parent) group = row.parent;
    const auto &header = w.entry(group);
    if (header.kind != "publication") return;
    out.publication = w.event(group);
    out.ordinal = uint32_t(pos-group);
    out.count = uint32_t(header.after);
}

static Number completion(const World &w, Position pos) {
    auto found = w.completions.find(pos);
    return found == w.completions.end() ? 0 : w.event(found->second);
}

st_context World::context(Position pos) const {
    st_context out{};
    if (!pos) return out;
    membership(*this,pos,out);
    while (pos) {
        const auto &row = entry(pos);
        if (row.kind == "begin") {
            if (row.member == "interrupt") break;
            if (row.member == "chain") {
                out.chain = event(pos);
                out.chain_finish = completion(*this,pos);
                break;
            }
            if (row.member == "action" && !out.action) {
                out.action = event(pos);
                out.action_finish = completion(*this,pos);
            }
        }
        pos = row.parent;
    }
    return out;
}

// Nested chains keep their enclosing work. A nested resolution supplies its
// own occurrence, and an interrupt cannot inherit the suspended operation.
Position World::resolving_work(Position pos) const {
    while (pos) {
        const auto &row = entry(pos);
        if (row.kind == "resolve") return row.reference;
        if (row.kind == "begin" && row.member == "interrupt") break;
        pos = row.parent;
    }
    return 0;
}

Number Runtime::inspect_context(Frame &f, const Instruction &i) {
    const auto ordinal = i.op == Op::group_member ? take(f.stack) : 0;
    auto pos = world.position(take(f.stack));
    if (!pos && i.op != Op::group_member) return 0;
    const auto &row = world.entry(pos);
    Number result;
    Name key;
    if (i.op == Op::work_of) {
        key = "work_of";
        result = world.event(world.resolving_work(pos));
    } else if (i.op == Op::group_member) {
        key = "group_member";
        result = world.group_member(pos,ordinal);
    } else {
        const auto c = world.context(pos);
        switch (i.op) {
        case Op::chain_of: key = "chain_of"; result = c.chain; break;
        case Op::action_of: key = "action_of"; result = c.action; break;
        case Op::group_of: key = "group_of"; result = c.publication; break;
        case Op::group_size: key = "group_size"; result = Number(c.count); break;
        default: throw std::logic_error("invalid context operation");
        }
    }
    world.append({world.revision,f.parent,actor,"recall",row.name,key,0,0,result,{ordinal},pos});
    return result;
}
}
