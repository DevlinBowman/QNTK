// Check the retained invocation path against the admitted program while indexes
// rebuild. Only open calls need scratch space, and only amendments copy arguments.
#pragma once
#include "runtime/world.hpp"
#include <algorithm>

namespace strata {
class Invocations {
    struct Call {
        Position opening;
        size_t boundary;
        bool admitted=false;
        Args changes={};

        const Args &effective(const World &w) const {
            return changes.empty() ? w.entry(opening).args : changes;
        }
    };
    std::vector<Call> calls;

    static size_t boundary(const Definition &d) {
        if (d.signature.kind=="procedure")
            for (size_t i=0;i<d.body.size();++i)
                if (d.body[i].op==Op::admitted) return i+1;
        return 0;
    }

    void begin(const World &w,const Entry &row,Position pos) {
        const auto &d=w.game->definition(row.name);
        check(d.signature.kind!="fact" && row.member==d.scope && row.args.size()==d.signature.params.size(),
              "invalid invocation");
        calls.push_back({pos,boundary(d)});
    }

    void amend(const World &w,const Entry &row) {
        const auto &rule=w.entry(row.parent);
        check(!calls.empty() && rule.kind=="rule" && rule.parent==calls.back().opening,"invalid amendment");
        auto &call=calls.back();
        const auto &opening=w.entry(call.opening);
        check(!call.admitted && opening.name==row.name && opening.actor==row.actor,"invalid amendment");
        const auto slot=w.game->definition(row.name).signature.slot(row.member);
        if (call.changes.empty()) call.changes=opening.args;
        check(call.changes.at(slot)==row.before,"invalid amendment");
        call.changes[slot]=row.after;
    }

    void stage(const World &w,const Entry &row) {
        const bool admission=row.kind=="admitted";
        const auto reason=admission ? "inconsistent admission" : "invalid completion";
        check(!calls.empty() && calls.back().opening==row.parent,reason);
        auto &call=calls.back();
        const auto &opening=w.entry(call.opening);
        check(opening.name==row.name && opening.actor==row.actor && call.effective(w)==row.args,reason);
        if (admission) {
            check(call.boundary && !call.admitted,reason);
            call.admitted=true;
        } else {
            check(bool(call.boundary)==call.admitted,reason);
            calls.pop_back();
        }
    }

    void failure(const World &w,const Entry &row) {
        if (row.kind=="veto") w.validate(Type::identity,row.subject);
        const auto owner=w.caller(row.parent);
        const auto &parent=w.entry(owner);
        if (parent.kind=="rule") {
            const auto &trigger=w.entry(parent.parent);
            // An expired fact still has its original identity and name.
            check(trigger.name==row.name && (trigger.kind=="identity" || trigger.args==row.args),
                  "invalid failed rule");
        } else {
            check(!calls.empty() && calls.back().opening==owner && parent.name==row.name &&
                  calls.back().effective(w)==row.args,"invalid failed invocation");
        }
        // Only an active ability or the root input can unwind. A completed
        // procedure may trigger the failure but cannot be its boundary.
        while (!calls.empty() && calls.back().opening>row.reference) calls.pop_back();
        check(!calls.empty() && calls.back().opening==row.reference,"invalid failure boundary");
        const auto &kind=w.game->definition(w.entry(row.reference).name).signature.kind;
        check(kind=="ability" || kind=="command" || kind=="interrupt","invalid failure boundary");
        calls.pop_back();
    }

public:
    void accept(const World &w,const Entry &row,Position pos) {
        if (row.kind=="begin") begin(w,row,pos);
        else if (row.kind=="amend") amend(w,row);
        else if (row.kind=="admitted" || row.kind=="finish") stage(w,row);
        else if (row.kind=="veto" || row.kind=="unavailable") failure(w,row);
    }

    // Completed bodies can still be suspended in after rules. Their anchor
    // already identifies the final inputs and the parent retains the request.
    void verify(const World &w) const {
        size_t next=0;
        for (const auto &paused:w.suspended.read()) for (const auto &frame:paused.frames) {
            const auto &anchor=w.entry(frame.anchor);
            check(anchor.name==frame.name,"inconsistent invocation");
            if (frame.phase==2) {
                const auto &original=anchor.kind=="finish" ? w.entry(anchor.parent) : anchor;
                check((anchor.kind=="finish" || anchor.kind=="fact") &&
                      frame.original==original.args && frame.args==anchor.args,"inconsistent invocation");
                continue;
            }
            check(next<calls.size(),"missing invocation");
            const auto &call=calls[next++];
            check(frame.anchor==call.opening && frame.original==anchor.args &&
                  frame.args==call.effective(w),"inconsistent invocation");
            const bool passed=frame.phase==1 && call.boundary && frame.pc>=call.boundary;
            check(passed==call.admitted,"inconsistent admission");
        }
        check(next==calls.size(),"unfinished invocation");
    }
};
}
