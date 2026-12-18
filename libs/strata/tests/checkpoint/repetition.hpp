// Distinguish an ordinary counted suspension from a damaged loop cursor
// that still references a real question. Only a complete loop can resume.
#pragma once
#include "fixture.hpp"

static void damaged_repetition(st_session *active) {
    for (bool missing : {true,false}) {
        auto fork=restore(active);
        auto &loops=fork->value.suspended.edit().back().frames.back().loops;
        expect(loops.size()==1 && loops.back().index==1,"counted frame");
        if (missing) loops.clear();
        else loops.back().index=0;
        auto copy=restore(fork.get());
        auto before=save(copy.get());
        st_offer q{};
        expect(st_pending(copy.get(),1,&q) && q.id,"counted offer");
        int32_t out;
        expect(!st_answer(copy.get(),q.revision,1,q.id,2,&out) && Name(st_error())=="invalid repetition","lost repetition");
        expect(save(copy.get())==before,"partial answer");
    }
}
