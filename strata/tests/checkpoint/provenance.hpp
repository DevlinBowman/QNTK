// Preserve the correct arity and checksum while changing only one stage of
// an interrupted proposal. Both restore paths must reject the contradiction.
#pragma once
#include "fixture.hpp"

static Session proposal_fixture() {
    std::unique_ptr<st_game, decltype(&st_destroy)> game(st_create(),st_destroy);
    auto g=game.get();
    expect(g && st_entity(g,1),"actor");
    expect(st_declare(g,"procedure","Pay","amount:int","void"),"proposal");
    expect(st_declare(g,"command","Run","","void"),"command");
    const st_code run[]={{"int",nullptr,nullptr,6},{"call","Pay"},{"return"}};
    const st_code cap[]={{"int",nullptr,nullptr,5},{"amend","amount"}};
    const st_code pay[]={{"admitted"},{"actor"},{"int"},{"int",nullptr,nullptr,2},
                         {"prompt","confirm"},{"drop"},{"return"}};
    expect(st_program(g,"body","Run","Run",run,std::size(run)),"caller");
    expect(st_program(g,"before","Clamp","Pay",cap,std::size(cap)),"clamp");
    expect(st_program(g,"body","Pay","Pay",pay,std::size(pay)),"pause");
    Session session(st_open(g),st_close);
    Number out;
    expect(session && st_submit(session.get(),0,1,"Run",nullptr,0,&out),"request");
    return restore(session.get());
}

static void contradictory_proposals() {
    auto session=proposal_fixture();
    auto s=session.get();
    reject(s,"inconsistent invocation",[](auto &w){ w.suspended.edit().back().frames.back().args[0]=6; });
    reject(s,"inconsistent invocation",[](auto &w){ w.suspended.edit().back().frames.back().original[0]=5; });
    reject(s,"invalid amendment",[](auto &w){
        for (auto &e:w.journal) if (e.kind=="amend") e.before=7;
    });
    reject(s,"inconsistent admission",[](auto &w){
        for (auto &e:w.journal) if (e.kind=="admitted") e.args[0]=6;
    });
    st_offer q{};
    Number out;
    expect(st_pending(s,1,&q) && st_answer(s,q.revision,1,q.id,1,&out),"answer");
    auto accepted=restore(s);
    reject(accepted.get(),"invalid completion",[](auto &w){
        for (auto &e:w.journal) if (e.kind=="finish" && e.name=="Pay") e.args[0]=6;
    });
}
