// A replay must reproduce the admitted inputs and their exact resumable state.
// Mutate a fork only. The original branch must remain replayable after refusal.
#pragma once

template<class Change> static void divergent(st_session *base,Change change) {
    Session branch(st_fork(base),st_close);
    change(branch->value);
    const auto bytes=save(branch.get());
    Session copy(st_replay(branch.get(),0),st_close);
    expect(!copy && Name(st_error())=="replay diverged","undetected replay divergence");
    expect(save(branch.get())==bytes,"replay changed source");
}

static void replay_integrity() {
    for (bool compact:{false,true}) {
        auto s=fixture(compact);
        divergent(s.get(),[](auto &w){ ++w.random; });
        divergent(s.get(),[](auto &w){ w.queue.edit().front().owner=2; });
        divergent(s.get(),[](auto &w){ ++w.watermark; });
        reject(s.get(),"inconsistent input",[](auto &w){ w.inputs[0].actor=2; });
        reject(s.get(),"inconsistent input",[](auto &w){ w.inputs[0].name="Cancel"; });
        reject(s.get(),"inconsistent input",[](auto &w){ w.inputs[0].args.push_back(1); });
        int32_t out;
        expect(st_submit(s.get(),1,1,"Number",nullptr,0,&out),"replay question");
        divergent(s.get(),[](auto &w){ w.suspended.edit().back().frames.back().stack.push_back(1); });
        st_offer offer{};
        expect(st_pending(s.get(),1,&offer) && offer.id,"replay pending");
        expect(st_answer(s.get(),2,1,offer.id,1,&out),"replay answer");
        reject(s.get(),"inconsistent input",[](auto &w){ w.inputs.back().args[0]=2; });
        reject(s.get(),"inconsistent input",[](auto &w){ ++w.inputs.back().answer; });
        Session copy(st_replay(s.get(),0),st_close);
        expect(copy && save(copy.get())==save(s.get()),"intact replay");
    }
}
