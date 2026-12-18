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

// Packet openings preserve the enclosing call. They never become call results.
Position World::caller(Position pos) const {
    while (pos && entry(pos).kind=="packet") pos=entry(pos).parent;
    return pos;
}

// Reuse the linked opening unless the contribution already belongs to a group.
// A copy starts a new undertaking even when it carries the source's arguments.
static Position opening(const World &w, Position pos, const Entry &row) {
    if (row.kind=="packet" || row.kind=="copy") return pos;
    if (row.kind!="begin" && row.kind!="fact" && row.kind!="enqueue") return 0;
    if (row.before && row.parent) {
        auto parent=row.parent;
        if (w.entry(parent).kind=="publication") parent=w.entry(parent).parent;
        if (parent) {
            const auto &group=w.entry(parent);
            if (group.kind=="packet" && !group.member.empty()) return parent;
        }
        return pos;
    }
    return 0;
}

// A scheduled item can borrow a checked application or a declaration
// opening at admission. A nested enqueue never borrows a previous resolution.
struct Packet {
    Position id=0;
    bool local=true;

    bool visit(const World &w, Position pos, const Entry &row) {
        if (row.kind=="rule") return true;
        if (row.removes_work()) {
            if (!id) id=w.packet_of(row.reference);
            return true;
        }
        if (!local) return false;
        if (auto owner=opening(w,pos,row)) {
            id=owner;
            return true;
        }
        if (row.kind=="enqueue") id=pos;
        if (row.kind=="begin" && row.member=="chain") local=false;
        return false;
    }
};

// Action and chain stop together. Work follows resolution through nested
// chains. Only packet ownership can continue along the queue origin edge.
Lineage World::lineage(Position pos, unsigned wanted) const {
    Lineage out{};
    Packet packet;
    auto &c=out.context;
    if (pos && (wanted & scopes)) membership(*this,pos,c);
    while (pos && wanted) {
        const auto &row=entry(pos);
        if (row.kind=="begin" && row.member=="interrupt") break;
        if ((wanted & scopes) && row.kind=="begin") {
            if (row.member=="chain") {
                c.chain=event(pos);
                c.chain_finish=completion(*this,pos);
                wanted &= ~scopes;
            } else if (row.member=="action" && !c.action) {
                c.action=event(pos);
                c.action_finish=completion(*this,pos);
            }
        }
        if ((wanted & resolution) && row.kind=="resolve") {
            out.work=row.reference;
            wanted &= ~resolution;
        }
        if ((wanted & ownership) && packet.visit(*this,pos,row)) wanted &= ~ownership;
        pos=row.parent;
    }
    out.packet=packet.id;
    return out;
}

Number Runtime::inspect_context(Frame &f, const Instruction &i) {
    const auto ordinal = i.op == Op::group_member ? take(f.stack) : 0;
    auto pos = world.position(take(f.stack));
    if (!pos && i.op != Op::group_member) return 0;
    const auto &row = world.entry(pos);
    Number result;
    Name key;
    if (i.op == Op::packet_of) {
        key = "packet_of";
        result = world.event(world.packet_of(pos));
    } else if (i.op == Op::work_of) {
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
