// Inspect only the affected suffix. Unknown effects, control transfers,
// requests and randomness close the window even when final values coincide.
#include "runtime/world.hpp"
#include <algorithm>

namespace strata {
static bool local_write(const World &world,const Entry &row,const Retraction &undo) {
    const auto &scope=*undo.scope;
    auto field=scope.fields.find(row.name);
    if (field!=scope.fields.end()) return undo.subjects.at(field->second)==row.subject;
    auto order=scope.orders.find(row.name);
    if (order==scope.orders.end() || undo.subjects.at(order->second)!=row.subject) return false;
    auto before=world.items(row.before), after=world.items(row.after);
    if (before.size()!=after.size()) return false;
    std::sort(before.begin(),before.end());
    std::sort(after.begin(),after.end());
    return before==after;
}

bool confined(const World &world,Position first,const Retraction &undo,Number actor,Position request) {
    if (!world.queue.read().empty() || !world.suspended.read().empty()) return false;
    const auto &scope=*undo.scope;
    for (Position pos=first; pos<=world.journal.size(); ++pos) {
        if (pos==request) continue;
        const auto &row=world.entry(pos);
        if (row.actor!=actor) return false;
        if (row.kind=="begin" && !row.parent) {
            if (!scope.commands.count(row.name)) return false;
        } else if (row.kind=="write") {
            if (!local_write(world,row,undo)) return false;
        } else if (row.kind=="fact") {
            if (!scope.facts.count(row.name)) return false;
        } else if (row.kind=="retracted" || row.kind=="retract") {
            if (!scope.commands.count(row.reference ? world.entry(row.reference).name : row.name)) return false;
        } else if (row.kind!="begin" && row.kind!="admitted" && row.kind!="finish" && row.kind!="rule" &&
                   row.kind!="packet" && row.kind!="batch" && row.kind!="publication" && row.kind!="recall" && row.kind!="identity") {
            return false;
        }
    }
    return true;
}

// The same command can still succeed after an earlier input is removed,
// yet perform different writes. Compare the effects of surviving inputs,
// ignoring journal positions and allocation-specific list handles.
static const Entry *next_effect(const World &world,Position &cursor,Position removed) {
    while (cursor<=world.journal.size()) {
        const auto &row=world.entry(cursor++);
        if (row.revision>removed && (row.kind=="write" || row.kind=="fact")) return &row;
    }
    return nullptr;
}

static bool same_value(const World &a,Number x,const World &b,Number y,Type type) {
    return type==Type::list ? a.items(x)==b.items(y) : x==y;
}

static bool same_effect(const World &a,const Entry &x,const World &b,const Entry &y) {
    if (x.revision!=y.revision || x.kind!=y.kind || x.name!=y.name || x.subject!=y.subject)
        return false;
    if (x.kind=="fact") {
        const auto &params=a.game->definition(x.name).signature.params;
        for (size_t i=0; i<params.size(); ++i)
            if (!same_value(a,x.args.at(i),b,y.args.at(i),params[i].type)) return false;
        return true;
    }
    const auto type=a.game->field(x.name).type;
    return same_value(a,x.before,b,y.before,type) && same_value(a,x.after,b,y.after,type);
}

bool preserves_survivors(const World &original,const World &branch,Position first,const Retraction &undo) {
    Position left=first,right=first;
    for (;;) {
        auto x=next_effect(original,left,undo.revision);
        auto y=next_effect(branch,right,undo.revision);
        if (!x || !y) return x==y;
        if (!same_effect(original,*x,branch,*y)) return false;
    }
}
}
