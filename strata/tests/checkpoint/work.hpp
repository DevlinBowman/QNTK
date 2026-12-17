// A valid signature alone cannot establish which program, argument, owner
// and source belong to each occurrence. Follow edits even under a sibling.
#pragma once

static Session queued_fixture(const char *mode) {
    std::unique_ptr<st_game,decltype(&st_destroy)> game(st_create(),st_destroy);
    auto g=game.get();
    expect(g && st_entity(g,1) && st_entity(g,2),"queue actors");
    expect(st_history(g,"mode",mode,""),"queue history");
    const st_code job[]={{"controller"},{"int"},{"int",nullptr,nullptr,2},{"prompt","confirm"},{"drop"},{"return"}};
    for (auto name:{"First","Other"}) {
        expect(st_declare(g,"procedure",name,"n:int","void"),"queue signatures");
        expect(st_program(g,"body",name,name,job,std::size(job)),"queue job");
    }
    const st_code prepare[]={
        {"actor"},{"int",nullptr,nullptr,3},{"enqueue","First"},{"let","work"},
        {"actor"},{"link"},{"copy"},{"ref",nullptr,nullptr,2},{"handoff"},
        {"local","work"},{"int",nullptr,nullptr,4},{"retarget_at","First","n"},
        {"local","work"},{"rewrite_at","First","Other"},{"return"},
    };
    expect(st_declare(g,"command","Prepare","","void"),"prepare signature");
    expect(st_program(g,"body","Prepare","Prepare",prepare,std::size(prepare)),"prepare");
    const st_code next[]={{"resolve"},{"return"}};
    expect(st_declare(g,"command","Next","","void"),"resolve signature");
    expect(st_program(g,"body","Next","Next",next,std::size(next)),"resolve");
    Session s(st_open(g),st_close);
    Number result;
    expect(s && st_submit(s.get(),0,1,"Prepare",nullptr,0,&result),"queued work");
    return restore(s.get());
}

static void delegated_resolution(st_session *s) {
    Number out;
    expect(st_submit(s,1,1,"Next",nullptr,0,&out),"resolve under handoff");
    auto suspended=restore(s);
    st_offer q{};
    expect(st_pending(suspended.get(),2,&q) && q.id,"handoff retained");
    reject(suspended.get(),"inconsistent frame controller",[](auto &w){
        w.suspended.edit().back().frames.back().controller=1;
    });
    expect(st_answer(suspended.get(),2,2,q.id,1,&out),"handoff answer");
    restore(suspended.get());
}

static void queue_integrity() {
    for (auto mode:{"inspection","replay","gameplay"}) {
        auto s=queued_fixture(mode);
        const auto &queue=s->value.queue.read();
        expect(queue.size()==2 && queue[0].name=="Other" && queue[0].args[0]==4 &&
               queue[1].owner==2 && queue[1].link==1,"edited and inherited work");
        reject(s.get(),"inconsistent pending work",[](auto &w){ w.queue.edit()[1].owner=1; });
        reject(s.get(),"inconsistent pending work",[](auto &w){ w.queue.edit()[0].name="First"; });
        reject(s.get(),"inconsistent pending work",[](auto &w){ w.queue.edit()[0].args[0]=3; });
        reject(s.get(),"inconsistent pending work",[](auto &w){ w.queue.edit()[0].link=2; });
        reject(s.get(),"inconsistent pending work",[](auto &w){ w.queue.edit()[1].link=0; });
        reject(s.get(),"invalid work handoff",[](auto &w){
            for (auto &row:w.journal) if (row.kind=="handoff") row.args[0]=2;
        });
        reject(s.get(),"invalid work retarget",[](auto &w){
            for (auto &row:w.journal) if (row.kind=="retarget") row.before=99;
        });
        delegated_resolution(s.get());
    }
}
