// One suspended resolution owns a list and a transient fact. Answering
// moves the member and closes the period, so recovery must preserve both indexes.
#pragma once
#include "fixture.hpp"

namespace paused_transfer {
static Session setup(st_event &work,st_offer &offer) {
    std::unique_ptr<st_game,decltype(&st_destroy)> g(st_create(),st_destroy);
    auto game=g.get();
    expect(game && st_entity(game,1) && st_entity(game,2) && st_entity(game,3) && st_entity(game,4),"transfer entities");
    expect(st_field(game,"Pack","list",0) && st_membership(game,"Pack","Zone",2),"pack");
    expect(st_field(game,"Score","int",0),"score");
    for (auto name:{"Open","Brief","Close"}) expect(st_declare(game,"fact",name,"","void"),name);
    expect(st_history(game,"mode","replay","") && st_history(game,"begin","round","Open") &&
           st_history(game,"end","round","Close") && st_history(game,"limit","Brief","round"),"period");
    const st_code job[]={
        {"empty"},{"ref",0,0,3},{"append"},{"let","cargo"},
        {"actor"},{"int"},{"int",0,0,1},{"prompt","pay"},{"let","price"},
        {"batch"},{"ref",0,0,1},{"empty"},{"set","Pack"},
        {"actor"},{"local","cargo"},{"ref",0,0,4},{"append"},{"set","Pack"},
        {"actor"},{"local","price"},{"set","Score"},{"end"},{"emit","Close"},{"return"},
    };
    const st_code start[]={
        {"emit","Open"},{"emit","Brief"},{"actor"},{"empty"},{"ref",0,0,3},{"append"},{"set","Pack"},
        {"ref",0,0,2},{"enqueue","Job"},{"return"},
    };
    const st_code run[]={{"resolve"},{"return"}};
    auto define=[&](const char *kind,const char *name,const char *type,const auto &code) {
        expect(st_declare(game,kind,name,"",type),name);
        expect(st_program(game,"body",name,name,code,std::size(code)),name);
    };
    define("procedure","Job","void",job);
    define("command","Start","event",start);
    define("command","Run","void",run);
    Session s(st_open(game),st_close);
    int32_t out;
    expect(s && st_submit(s.get(),0,1,"Start",nullptr,0,&work),"start");
    expect(st_submit(s.get(),1,2,"Run",nullptr,0,&out),"resolve");
    expect(st_pending(s.get(),2,&offer) && offer.id && offer.revision==2,"transfer question");
    return restore(s.get());
}

static void verify(st_session *s,st_event work,const st_offer &request,bool done) {
    int32_t owner,list,member,score;
    uint32_t count;
    expect(st_find(s,"Pack",3,nullptr,0,&owner,1,&count) && count==1 && owner==(done ? 2 : 1),"owner");
    expect(st_at(s,st_size(s),owner,"Pack",&list) && st_list_item(s,list,1,&member) && member==3,"contents");
    expect(st_list_item(s,list,0,&member) && member==(done ? 2 : 1),"pack size");
    expect(st_find(s,"Pack",4,nullptr,0,&owner,1,&count) && count==unsigned(done),"new membership");
    if (done) expect(owner==2 && st_list_item(s,list,2,&member) && member==4,"new member");
    expect(st_at(s,st_size(s),2,"Score",&score) && score==int(done),"payment");
    st_event last;
    expect(st_event_at(s,st_size(s),&last),"last event");
    expect(st_events(s,"Brief",0,last,nullptr,0,&count) && count==unsigned(!done),"retirement");
    st_offer offer{};
    expect(st_pending(s,1,&offer) && !offer.id,"other seat");
    expect(st_pending(s,2,&offer) && offer.id==(done ? 0 : request.id),"request ownership");
    st_work_progress status{};
    expect(st_work_state(s,work,&status),"work state");
    expect(Name(status.status)==(done ? "resolved" : "suspended"),"resolution status");
    if (!done) {
        st_event question;
        expect(st_event_at(s,request.id,&question) && status.request==question,"request link");
        expect(offer.revision==request.revision && offer.low==0 && offer.high==1,"retry options");
    }
}
}
