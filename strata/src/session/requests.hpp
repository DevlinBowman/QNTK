// Reconstruct only active questions during the journal walk. Transfers change
// the top chooser without changing the initiator or the recorded offer.
#pragma once
#include "runtime/world.hpp"

namespace strata {
class Requests {
    std::vector<Request> stack;

    // Resume under the original actor until an actual resolution changes
    // control. Ordinary calls and publication listeners inherit that authority.
    static void controllers(const World &w,const Execution &pause) {
        auto controller=pause.initiator;
        for (const auto &frame:pause.frames) {
            const auto &anchor=w.entry(frame.anchor);
            const auto &opening=anchor.kind=="finish" ? w.entry(anchor.parent) : anchor;
            if (opening.parent) {
                const auto &parent=w.entry(opening.parent);
                if (parent.kind=="resolve") controller=parent.after;
            }
            check(frame.controller==controller,"inconsistent frame controller");
        }
    }

    void transfer(const World &w,const Entry &row) {
        check(!stack.empty() && stack.back().id==row.reference &&
              row.name==stack.back().name && row.args.size()==2 &&
              row.args[0]==stack.back().chooser,"inconsistent request transfer");
        w.validate(Type::identity,row.args[1]);
        stack.back().chooser=row.args[1];
    }

    void respond(const World &w,const Entry &row) {
        check(!stack.empty() && stack.back().id==row.parent &&
              row.name==stack.back().name && stack.back().chooser==row.actor,
              "inconsistent request response");
        const auto &question=stack.back();
        if (row.kind=="decline") {
            check(w.entry(question.id).args.size()==5,"unexpected decline");
        } else {
            check(row.args.size()==1 && w.offered(question,row.args.front()),"unoffered answer");
        }
        stack.pop_back();
    }

public:
    void accept(const World &w,const Entry &row,Position pos) {
        if (row.kind=="request") {
            const auto &args=row.args;
            check(args.size()==4 || (args.size()==5 && args[4]==1),"inconsistent request policy");
            w.validate(Type::identity,args[0]);
            stack.push_back({pos,args[0],args[1],args[2],args[3],row.name});
        } else if (row.kind=="transfer") transfer(w,row);
        else if (row.kind=="answer" || row.kind=="decline") respond(w,row);
    }

    void verify(const World &w) const {
        const auto &paused=w.suspended.read();
        check(stack.size()==paused.size(),"inconsistent request depth");
        for (size_t i=0;i<stack.size();++i) {
            controllers(w,paused[i]);
            check(stack[i].id==paused[i].request.id,"inconsistent request order");
            check(stack[i].chooser==paused[i].request.chooser,"inconsistent request chooser");
        }
    }
};
}
