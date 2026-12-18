// Rebuild the journal indexes in append order so restored events and
// pending work have the same relationships as live execution.
#pragma once
#include "session/invocations.hpp"
#include "session/requests.hpp"
#include "session/work.hpp"

namespace strata {
// Each accepted input starts one revision. Period retirement may compact
// positions after an answer, but never removes its request or revision root.
static void validate_input(const World &w,const Entry &row) {
    if (!w.game->history.keeps_inputs()) return;
    const auto &input=w.inputs[row.revision-1];
    check(input.actor==row.actor && input.args==row.args,"inconsistent input");
    if (row.kind=="answer" || row.kind=="decline") {
        const auto &request=w.entry(row.parent);
        const bool compacted=!w.game->history.limits.empty() && input.answer>=row.parent &&
                             input.answer<=Position(request.serial);
        check(input.name.empty() && (input.answer==row.parent || compacted),"inconsistent input");
    } else {
        check((row.kind=="begin" || row.kind=="retracted" || row.kind=="retract")
            && !input.answer && input.name==row.name,"inconsistent input");
    }
}

// A denial retains the attempt after rollback. Grouped publications keep their header.
static void validate_parent(const World &w, const Entry &row, Position pos) {
    if (row.kind == "packet") {
        const auto &owner=w.entry(w.caller(row.parent));
        check(owner.kind=="begin" && owner.name==row.name,"invalid packet owner");
        const auto &body=w.game->definition(owner.name).body;
        check(row.before>0 && size_t(row.before)<=body.size(),"invalid packet instruction");
        const auto &opening=body[row.before-1];
        check(opening.op==Op::packet && opening.name==row.member,"invalid packet application");
    }
    if (row.kind == "denied") {
        const auto &attempt = w.entry(row.parent);
        check(attempt.kind == "attempt" && attempt.name == row.name && attempt.args == row.args,
              "invalid denial");
    } else if (row.kind == "fact") {
        const auto &signature = w.game->definition(row.name).signature;
        check(signature.kind == "fact" && signature.params.size() == row.args.size(), "invalid fact");
        check(row.parent, "invalid fact parent");
        const auto &parent = w.entry(row.parent);
        if (parent.kind == "publication")
            check(pos - row.parent <= Position(parent.after), "invalid fact parent");
    }
}

static void rebuild_history(World &w) {
    PendingWork work;
    check(w.watermark >= 0, "invalid event watermark");
    for (auto [rev, floor] : w.reservations)
        check(rev <= w.revision && floor >= 0 && floor <= w.watermark, "invalid event reservation");
    Invocations calls;
    Requests requests;
    Position revision=0;
    Number serial = 0;
    for (Position pos = 1; pos <= w.journal.size(); ++pos) {
        const auto &e = w.entry(pos);
        check(e.revision && e.revision <= w.revision && e.parent < pos && e.reference < pos, "broken history");
        check(serial < e.serial && e.serial <= w.watermark, "invalid event order");
        if (e.kind=="decline") check(e.args.empty(),"unexpected decline values");
        if (e.kind=="recall") check(!w.game->history.published_only,"unexpected recall");
        calls.accept(w,e,pos);
        requests.accept(w,e,pos);
        validate_parent(w,e,pos);
        if (e.revision!=revision) {
            check(e.revision==revision+1,"inconsistent revision");
            validate_input(w,e);
            revision=e.revision;
        }
        work.accept(w,e,pos);
        if (e.kind == "request" && e.reference) w.work_origin(w.event(e.reference));
        if (e.kind == "publication") {
            check(e.after > 0 && Position(e.after) <= w.journal.size()-pos, "invalid publication");
            for (uint32_t i = 1; i <= uint32_t(e.after); ++i) w.group_member(pos,i);
        }
        serial = e.serial;
        w.index(pos);
    }
    check(revision==w.revision,"inconsistent revision");
    calls.verify(w);
    requests.verify(w);
    work.verify(w);
}
}
