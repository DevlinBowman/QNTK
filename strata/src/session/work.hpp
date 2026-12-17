// Checkpoint queues must agree with their recorded openings and edits.
// Keep scratch state only while each occurrence is pending.
#pragma once
#include "runtime/world.hpp"

namespace strata {
class PendingWork {
    std::unordered_map<Position,Work> active;

    void open(const World &w,const Entry &row,Position pos) {
        const auto &s=w.game->definition(row.name).signature;
        check((s.kind=="procedure" || s.kind=="ability") && s.params.size()==row.args.size(),
              "invalid work opening");
        if (row.kind=="copy") {
            const auto &source=w.entry(row.reference);
            check(source.opens_work(),"invalid copy origin");
            if (row.subject) {
                const auto parent=active.find(row.reference);
                check(parent!=active.end() && parent->second.link==row.subject,"invalid copy link");
            }
        } else check(!row.subject && !row.reference,"invalid work opening");
        active.emplace(pos,Work{row.name,row.args,row.after,pos,row.subject});
    }

    static void edit(const World &w,Work &item,const Entry &row) {
        check(item.name==row.name,"invalid work edit");
        if (row.kind=="handoff") {
            check(row.args.size()==2 && row.args[0]==item.owner,"invalid work handoff");
            item.owner=row.args[1];
        } else if (row.kind=="link") {
            check(!item.link && row.subject,"invalid work link");
            item.link=row.subject;
        } else if (row.kind=="rewrite") {
            w.game->definition(item.name).signature.check_replacement(w.game->definition(row.member).signature);
            item.name=row.member;
        } else {
            auto slot=w.game->definition(item.name).signature.slot(row.member);
            check(item.args.at(slot)==row.before,"invalid work retarget");
            item.args[slot]=row.after;
        }
    }

public:
    void accept(const World &w,const Entry &row,Position pos) {
        if (row.opens_work()) return open(w,row,pos);
        const bool removal=row.kind=="resolve" || row.kind=="cancel" || row.kind=="withdraw";
        if (!removal && row.kind!="handoff" && row.kind!="link" &&
            row.kind!="rewrite" && row.kind!="retarget") return;
        auto found=active.find(row.reference);
        check(found!=active.end(),"expected a work event");
        if (!removal) return edit(w,found->second,row);
        const auto &item=found->second;
        check(row.name==item.name && row.args==item.args &&
              (row.kind=="withdraw" ? row.subject==item.link : row.after==item.owner),
              "inconsistent work removal");
        active.erase(found);
    }

    void verify(const World &w) const {
        for (const auto &[origin,state]:w.progress) {
            check(w.entry(origin).opens_work(),"expected a work event");
            check(state.transition,"missing work transition");
        }
        Position prior=0;
        for (const auto &item:w.queue.read()) {
            if (item.link) w.validate(Type::reference,item.link);
            w.validate(Type::reference,item.owner);
            w.validate_arguments(w.game->definition(item.name).signature,item.args);
            check(prior<item.origin && w.entry(item.origin).opens_work(),"invalid work order");
            check(!w.progress.count(item.origin),"removed work still pending");
            const auto &expected=active.at(item.origin);
            check(item.name==expected.name && item.owner==expected.owner &&
                  item.args==expected.args && item.link==expected.link,"inconsistent pending work");
            prior=item.origin;
        }
        check(active.size()==w.queue.read().size(),"missing pending work");
    }
};
}
