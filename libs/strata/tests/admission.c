// Rejected native declarations must leave their names available for retry.
// Check malformed input alongside valid requests without relying on Lua validation.
#include "strata.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CHECK(x) do { if (!(x)) { fprintf(stderr,"%d: %s (%s)\n",__LINE__,#x,st_error()); exit(1); } } while (0)

static void records(st_game *g) {
    st_node nodes[]={{0,ST_BOOLEAN,"flag",NULL,0,1},{1,ST_TEXT,"label","ok",0,0}};
    CHECK(!st_define_record(g,"Test","row",NULL,1));
    CHECK(!st_define_record(g,"Test","row",nodes,2));
    nodes[0].value=2;
    CHECK(!st_define_record(g,"Test","row",nodes,1));
    nodes[0].kind=ST_TABLE;
    nodes[1].text=NULL;
    CHECK(!st_define_record(g,"Test","row",nodes,2));
    nodes[1].text="ok";
    CHECK(st_define_record(g,"Test","row",nodes,2));
    CHECK(st_define_record(g,"Test","empty",NULL,0));
    CHECK(st_define_record(g,"Takeback","notes",nodes,2));
    nodes[0].key=NULL;
    CHECK(!st_define_takeback(g,"scope",nodes,1));
    nodes[0].key="";
    CHECK(!st_define_takeback(g,"scope",nodes,1));
}

// A collision on the public projection must leave no executable scope.
// A failed declaration can be corrected and registered under the same id.
static void corrections(void) {
    st_game *g=st_create();
    st_node nodes[]={{0,ST_TABLE,"commands",NULL,0,0},{1,ST_BOOLEAN,"Edit",NULL,0,1},
                     {0,ST_TABLE,"fields",NULL,0,0},{3,ST_INTEGER,"x",NULL,0,1}};
    st_code undo[]={{"int",NULL,NULL,1},{"history","Edit",NULL,0},{"actor",NULL,NULL,0},
                    {"takeback","Edit","Local",0},{"return",NULL,NULL,0}};
    CHECK(g && st_field(g,"x","int",0));
    CHECK(st_declare(g,"command","Undo","","void"));
    CHECK(!st_define_takeback(g,"Local",nodes,4));
    CHECK(st_declare(g,"command","Edit","","void"));
    CHECK(st_define_record(g,"Takeback","Local",nodes,4));
    CHECK(!st_define_takeback(g,"Local",nodes,4));
    CHECK(!st_program(g,"body","Undo","Undo",undo,5));
    CHECK(strstr(st_error(),"unknown takeback scope"));
    nodes[3].value=2;
    CHECK(!st_define_takeback(g,"Retry",nodes,4));
    nodes[3].value=1;
    CHECK(st_define_takeback(g,"Retry",nodes,4));
    CHECK(!st_define_takeback(g,"Retry",nodes,4));
    undo[3].member="Retry";
    CHECK(st_program(g,"body","Undo","Undo",undo,5));
    st_destroy(g);
}

static void declarations(void) {
    st_game *g=st_create();
    CHECK(!st_count(NULL) && g && st_entity(g,1));
    CHECK(!st_entity(g,0) && !st_entity(g,1));
    CHECK(st_field(g,"items","list",0) && !st_membership(g,"items","Zone",65537));
    CHECK(st_membership(g,"items","Zone",65536));
    CHECK(st_field(g,"here","bool",0) && st_field(g,"always","bool",1));
    CHECK(!st_claim(g,"always","Zone") && !st_claim(g,"items","Zone"));
    CHECK(st_claim(g,"here","Zone") && !st_require_membership(g,"here","Zone"));
    CHECK(st_field(g,"must","bool",0) && st_require_membership(g,"must","Zone"));
    CHECK(!st_claim(g,"must","Zone"));
    CHECK(st_declare(g,"procedure","Apply","who:ref","void"));
    CHECK(st_declare(g,"procedure","Long","who:ref n:int","void"));
    CHECK(st_declare(g,"procedure","Wrong","who:int","void"));
    CHECK(st_declare(g,"procedure","Renamed","unit:ref","void"));
    CHECK(st_route(g,"Choose",1,"Apply"));
    CHECK(!st_route(g,"Choose",2,"Long"));
    CHECK(!st_route(g,"Choose",2,"Wrong"));
    CHECK(!st_route(g,"Choose",2,"Renamed"));
    CHECK(st_route(g,"Choose",2,"Apply"));
    st_destroy(g);
}

static void bodies(st_game *g) {
    const st_code done[]={{"return",NULL,NULL,0}};
    const st_code choice[]={{"actor",NULL,NULL,0},{"int",NULL,NULL,0},{"int",NULL,NULL,2},
                            {"prompt","number",NULL,0},{"return",NULL,NULL,0}};
    const st_code incomplete[]={{"bool",NULL,NULL,1},{"if",NULL,NULL,0}};
    const st_code unfinished[]={{"int",NULL,NULL,7},{"let","n",NULL,0}};
    const st_code query[]={{"arg","who",NULL,0},{"return",NULL,NULL,0}};
    CHECK(st_declare(g,"fact","Seen","","void"));
    CHECK(st_declare(g,"command","Pass","","void"));
    CHECK(st_declare(g,"command","Bid","","int"));
    CHECK(st_declare(g,"query","Who","who:ref","ref"));
    CHECK(!st_program(g,"unknown","Rule","Seen",done,1));
    CHECK(!st_program(g,"before","Rule","Seen",done,1));
    CHECK(!st_program(g,"body","Other","Pass",done,1));
    CHECK(!st_program(g,"body","Pass","Pass",NULL,1));
    CHECK(!st_program(g,"body","Pass","Pass",done,0));
    static const st_code oversized[4097]={0};
    CHECK(!st_program(g,"body","Pass","Pass",oversized,4097));
    CHECK(!st_program(g,"body","Pass","Pass",incomplete,2));
    CHECK(strstr(st_error(),"unfinished branch"));
    CHECK(!st_program(g,"body","Pass","Pass",unfinished,2));
    CHECK(strstr(st_error(),"requires a return"));
    CHECK(st_program(g,"body","Pass","Pass",done,1));
    CHECK(!st_program(g,"body","Pass","Pass",done,1));
    CHECK(st_program(g,"body","Bid","Bid",choice,5));
    CHECK(st_program(g,"body","Who","Who",query,2));
}

static void inspect(st_session *s) {
    st_diagnostic reports[5];
    st_verdict out[5];
    char name[258];
    memset(name,'x',257);
    name[257]=0;
    const st_candidate probes[]={{NULL,NULL,0,0},{"Pass",NULL,0,-1},{name,NULL,0,0},
                                 {"Pass",NULL,65,0},{"Pass",NULL,0,0}};
    CHECK(st_probe(s,0,1,NULL,0,NULL));
    CHECK(!st_probe(s,0,1,probes,1,NULL));
    CHECK(st_probe_detailed(s,0,1,probes,5,out,reports));
    for (int i=0;i<4;i++) CHECK(out[i].status==ST_INVALID);
    CHECK(!strcmp(reports[1].code,"input.kind"));
    CHECK(out[4].status==ST_ALLOWED);
    CHECK(st_project_many(s,1,NULL,0) && !st_project_many(s,1,NULL,1));
    const char *key=NULL;
    uint32_t n;
    const st_node *nodes;
    CHECK(st_record_keys(s,"Unknown",&key,1,&n) && !n);
    CHECK(!st_record(s,"Test","absent",&nodes,&n));
    CHECK(st_record(s,"Test","row",&nodes,&n) && n==2 && !strcmp(nodes[1].text,"ok"));
    int32_t result;
    CHECK(!st_query(s,1,"Who",NULL,1,&result));
    CHECK(!st_diagnostic_at(0,NULL));
}

static void prompts(st_session *s) {
    int32_t result;
    st_event work;
    st_offer q;
    CHECK(!st_answer(s,0,1,0,0,&result) && !st_answer(s,0,1,1,0,&result));
    CHECK(st_pending_kind(s,1)==ST_VALUE && st_pending_work(s,1,&work) && !work);
    CHECK(st_submit(s,0,1,"Bid",NULL,0,&result));
    CHECK(st_pending(s,1,&q) && q.id && q.revision==1);
    CHECK(st_pending_kind(s,1)==ST_VALUE && st_pending_kind(s,2)==ST_VALUE);
    CHECK(st_pending_work(s,2,&work) && !work);
    CHECK(!st_answer(s,1,1,q.id+1,2,&result) && !st_answer(s,1,2,q.id,2,&result));
    CHECK(st_answer(s,1,1,q.id,2,&result) && result==2);
    CHECK(st_submit(s,2,1,"Pass",NULL,0,&result));
}

// Unlike the table API, a C host can send duplicate or unmatched
// period halves, or repeat a registration after a refusal.
static void history_options(void) {
    CHECK(st_shared_rows(NULL)==0 && st_retention_count(NULL)==0);
    st_game *g=st_create();
    CHECK(g && st_entity(g,1));
    CHECK(!st_history(g,"collections","sometimes",""));
    CHECK(st_history(g,"collections","published",""));
    CHECK(st_history(g,"collections","all",""));
    CHECK(!st_history(g,"other","round","Begin"));
    CHECK(!st_history(g,"end","match","Close"));
    CHECK(st_history(g,"begin","round","Begin"));
    CHECK(!st_history(g,"begin","round","Begin"));
    CHECK(!st_open(g) && strstr(st_error(),"incomplete history periods"));
    CHECK(st_history(g,"end","other","Close"));
    CHECK(!st_history(g,"end","other","Close"));
    CHECK(!st_open(g) && strstr(st_error(),"invalid history period"));
    st_destroy(g);
}

int main(void) {
    corrections();
    history_options();
    declarations();
    st_game *g=st_create();
    CHECK(g && st_entity(g,1) && st_entity(g,2));
    records(g);
    bodies(g);
    st_session *s=st_open(g);
    st_destroy(g);
    CHECK(s);
    inspect(s);
    prompts(s);
    st_close(s);
    return 0;
}
