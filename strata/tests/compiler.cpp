// Check native admission at the exact failing instruction, then reuse each
// declaration and rule name in a working catalog. No Lua validation intervenes.
#include "strata.h"
#include <cstdlib>
#include <iostream>
#include <memory>
#include <string>

using Code = std::initializer_list<st_code>;

static void expect(bool ok, const std::string &label) {
    if (!ok) {
        std::cerr << label << " (" << st_error() << ")\n";
        std::exit(1);
    }
}

static void catalog(st_game *g) {
    expect(st_entity(g,1),"entity");
    expect(!st_declare(g,"unknown","Run","","void"),"unknown kind");
    expect(!st_declare(g,"command","","","void"),"empty name");
    expect(!st_declare(g,"command","Bad name","","void"),"spaces");
    expect(!st_declare(g,"fact","Signal","","int"),"fact result");
    expect(!st_declare(g,"command","Run","n:void","void"),"void input");
    expect(!st_declare(g,"command","Run","n:int n:int","void"),"duplicate input");
    expect(st_declare(g,"command","Run","n:int","void"),"command");
    expect(st_declare(g,"command","Value","","int"),"command result");
    expect(st_declare(g,"interrupt","Stop","","void"),"interrupt");
    expect(st_declare(g,"query","Read","","int"),"query");
    expect(st_declare(g,"procedure","Job","n:int","void"),"procedure");
    expect(st_declare(g,"procedure","Other","n:ref","void"),"parameter type");
    expect(st_declare(g,"procedure","Rename","m:int","void"),"parameter name");
    expect(st_declare(g,"procedure","Short","","void"),"arity");
    expect(st_declare(g,"procedure","Yield","n:int","int"),"result");
    expect(st_declare(g,"ability","Effect","n:int","void"),"ability");
    expect(st_declare(g,"fact","Signal","items:list","void"),"fact");
    expect(st_route(g,"Lookup",1,"Read"),"query route");
}

struct Site {
    st_game *game;
    const char *owner;
    const char *phase="body";
    void reject(Code code, const char *reason) const {
        const char *name=std::string(phase)=="body" ? owner : "Retry";
        std::string expected=std::string(name)+" token "+std::to_string(code.size())+": "+reason;
        expect(!st_program(game,phase,name,owner,code.begin(),code.size()),expected);
        expect(expected==st_error(),expected);
        st_diagnostic issue{};
        expect(st_diagnostic_at(0,&issue) && issue.instruction==code.size() &&
               std::string(issue.operation)==name,"wrong admission site");
    }
};

static void scopes(st_game *g) {
    Site run{g,"Run"}, query{g,"Read"}, before{g,"Run","before"}, after{g,"Run","after"};
    query.reject({{"batch"}},"invalid batch");
    run.reject({{"int"},{"batch"}},"invalid batch");
    run.reject({{"results","Signal"}},"facts have no call results");
    run.reject({{"each","unit"}},"missing operand");
    run.reject({{"entities"},{"filter","x"},{"entities"},{"scan","y","z"}},"expected an enclosing accumulator");
    run.reject({{"entities"},{"flat_refs","x","other"}},"invalid flatten mode");
    run.reject({{"provided","n"}},"provided requires a direct question");
    run.reject({{"history_by","Signal","items"}},"history key must be scalar");
    run.reject({{"int"},{"existed"}},"expected reference or identity");
    run.reject({{"assign","x"}},"not an assignable local x");
    run.reject({{"amend","n"}},"only before rules can amend");
    before.reject({{"entities"},{"filter","item"},{"amend","n"}},"only before rules can amend");
    run.reject({{"entities"},{"filter","unit"},{"set","x"}},"read only query");
    run.reject({{"publication"},{"set","x"}},"read only query");
    run.reject({{"publication"},{"entities"},{"filter","x"},{"emit","Signal"}},"read only program");
    run.reject({{"call","Stop"}},"incorrect invocation of Stop");
    query.reject({{"attempt","Read"}},"read only program");
    query.reject({{"available"}},"read only program");
    run.reject({{"test"}},"test requires a query");
    run.reject({{"mandatory"},{"return"}},"return outside operation body");
    after.reject({{"return"}},"return outside operation body");
    query.reject({{"count"}},"missing operand");
    run.reject({{"bool",nullptr,nullptr,2}},"invalid boolean");
}

static void work(st_game *g) {
    Site run{g,"Run"}, query{g,"Read"}, procedure{g,"Job"};
    run.reject({{"int"},{"queue","Run"}},"expected queueable definition");
    run.reject({{"copy_pending","Run","n"}},"expected queueable definition");
    run.reject({{"copy_pending","Effect","n"}},"missing operand");
    run.reject({{"opening"},{"mystery_at"}},"unknown pending instruction");
    run.reject({{"matching","Run"}},"expected queueable definition");
    run.reject({{"enqueue_by","Lookup"}},"cannot enqueue query");
    query.reject({{"rewrite","Job","Other"}},"incompatible replacement");
    for (auto name : {"Effect","Yield","Short"})
        run.reject({{"rewrite","Job",name}},"incompatible replacement");
    for (auto name : {"Other","Rename"})
        run.reject({{"rewrite","Job",name}},"incompatible parameter");
    query.reject({{"retarget","Job","n"}},"invalid pending amendment");
    run.reject({{"retarget","Run","n"}},"invalid pending amendment");
    run.reject({{"cancel","deferred"}},"invalid cancellation policy");
    run.reject({{"disposition","failed"}},"invalid resolution disposition");
    procedure.reject({{"disposition","stalled"}},"invalid resolution disposition");
    Site{g,"Job","after"}.reject({{"disposition","failed"}},"invalid resolution disposition");
    query.reject({{"again","Job"}},"expected repeatable procedure");
    run.reject({{"again","Run"}},"expected repeatable procedure");
}

// Ranking is a property of an uncompiled query. A rejected submission
// must leave the query open for the valid ranking and tie policy.
static void rankings(st_game *g) {
    expect(st_declare(g,"query","Next","","event"),"ranked query");
    Site next{g,"Next"};
    next.reject({{"ranked_work","Pool"}},"missing resolution ranks");
    Site{g,"Run"}.reject({{"ranked_work","Pool"}},"missing resolution ranks");
    Site{g,"Run","after"}.reject({{"ranked_work","Pool"}},"missing resolution ranks");
    expect(!st_rank(g,"Run","Job",1),"command rank owner");
    expect(!st_rank(g,"Next","Run",1),"command rank target");
    expect(st_rank(g,"Next","Effect",1),"ability rank");
    expect(st_rank(g,"Next","Job",2),"procedure rank");
    next.reject({{"ranked_work","Pool",nullptr,2}},"invalid resolution tie");
    const st_code body[]={{"opening"},{"ranked_work","Pool"},{"return"}};
    expect(st_program(g,"body","Next","Next",body,3),"rank retry");
    expect(!st_rank(g,"Next","Other",3),"sealed rank owner");
    Site{g,"Run"}.reject({{"pending","Effect","absent"}},"Effect has no parameter absent");
}

static void authority(st_game *g) {
    Site run{g,"Run"}, query{g,"Read"}, before{g,"Run","before"}, after{g,"Run","after"};
    run.reject({{"transfer"}},"requires interrupt");
    Site{g,"Stop","after"}.reject({{"transfer"}},"requires interrupt");
    Site{g,"Stop"}.reject({{"batch"},{"transfer"}},"requires interrupt");
    before.reject({{"entities"},{"filter","x"},{"deny"}},"read only program");
    before.reject({{"deny"},{"return"}},"return outside operation body");
    run.reject({{"batch"},{"prompt","ask"}},"cannot suspend here");
    run.reject({{"prompt","ask","sometimes"}},"unknown input policy");
    query.reject({{"veto","stop"}},"veto requires an interruptible body");
    after.reject({{"veto","stop"}},"veto requires an interruptible body");
    run.reject({{"mandatory"},{"veto","stop"}},"veto requires an interruptible body");
    const char *reason="retraction requires a void command";
    query.reject({{"retract","Run"}},reason);
    after.reject({{"retract","Run"}},reason);
    Site{g,"Job"}.reject({{"retract","Run"}},reason);
    Site{g,"Value"}.reject({{"retract","Run"}},reason);
    run.reject({{"retract","Job"}},reason);
    after.reject({{"takeback","Run","Scope"}},"takeback requires a void command");
}

static void retry(st_game *g) {
    const st_code done[]={{"return"}}, result[]={{"int",nullptr,nullptr,7},{"return"}};
    for (auto name : {"Stop","Run","Job","Other","Short","Rename","Effect"})
        expect(st_program(g,"body",name,name,done,1),name);
    for (auto name : {"Read","Value","Yield"})
        expect(st_program(g,"body",name,name,result,2),name);
    const st_code amendment[]={{"int"},{"amend","n"}};
    expect(st_program(g,"before","Retry","Run",amendment,2),"retry rule");
    std::unique_ptr<st_session,decltype(&st_close)> session(st_open(g),st_close);
    int32_t n=2,out=0;
    expect(session && st_query(session.get(),1,"Next",nullptr,0,&out) && !out,"rank empty queue");
    expect(session && st_submit(session.get(),0,1,"Run",&n,1,&out),"execute after retry");
    expect(st_query(session.get(),1,"Read",nullptr,0,&out) && out==7,"query after retry");
}

int main() {
    std::unique_ptr<st_game,decltype(&st_destroy)> game(st_create(),st_destroy);
    auto g=game.get();
    expect(g,"create");
    catalog(g);
    scopes(g);
    work(g);
    authority(g);
    rankings(g);
    retry(g);
}
