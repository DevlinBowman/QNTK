// Exercise nested requests, transferred authority and accepted answers.
// A checksummed snapshot must agree with the original opening and handoffs.
#pragma once

static void request_authority() {
    for (bool compact:{false,true}) {
        auto s=fixture(compact);
        int32_t out;
        expect(st_submit(s.get(),1,1,"Choose",nullptr,0,&out),"ask");
        reject(s.get(),"inconsistent request chooser",[](auto &w){
            w.suspended.edit().back().request.chooser=2;
        });
        reject(s.get(),"inconsistent request initiator",[](auto &w){
            w.suspended.edit().back().initiator=2;
        });
        reject(s.get(),"inconsistent frame controller",[](auto &w){
            w.suspended.edit().back().frames.front().controller=2;
        });
        reject(s.get(),"inconsistent request parent",[](auto &w){
            w.journal.back().parent=1;
        });
        expect(st_submit(s.get(),2,1,"Pass",nullptr,0,&out),"transfer");
        s=restore(s.get());
        reject(s.get(),"inconsistent request chooser",[](auto &w){
            w.suspended.edit().back().request.chooser=1;
        });
        reject(s.get(),"inconsistent request transfer",[](auto &w){
            for (auto &e:w.journal) if (e.kind=="transfer") e.args[0]=2;
        });
        expect(st_submit(s.get(),3,2,"Interject",nullptr,0,&out),"nested");
        s=restore(s.get());
        st_offer q{};
        expect(st_pending(s.get(),2,&q) && q.id,"nested authority");
        expect(st_answer(s.get(),4,2,q.id,3,&out) && out==3,"nested answer");
        s=restore(s.get());
        expect(st_pending(s.get(),2,&q) && q.id,"transferred authority");
        expect(!st_answer(s.get(),5,1,q.id,1,&out),"former chooser");
        expect(st_answer(s.get(),5,2,q.id,1,&out) && out==1,"transferred answer");
        s=restore(s.get());
        reject(s.get(),"inconsistent request response",[](auto &w){
            for (auto &e:w.journal) if (e.kind=="answer") e.actor=1;
        });
        reject(s.get(),"unoffered answer",[](auto &w){
            for (auto &e:w.journal) if (e.kind=="answer") e.args[0]=99;
        });
        Session replay(st_replay(s.get(),0),st_close);
        expect(replay && save(replay.get())==save(s.get()),"transferred replay");
    }
}
