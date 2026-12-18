// Exercise the public host boundary directly. Lua's helpers must not be
// required for prompt privacy, valid checkpoints or bounded history reads.
#include "strata.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CHECK(expr) do { if (!(expr)) { fprintf(stderr, "%d: %s (%s)\n", __LINE__, #expr, st_error()); exit(1); } } while (0)
#define BODY(name,code) CHECK(st_program(g,"body",name,name,code,sizeof(code)/sizeof(*code)))

static void malformed_catalog(void) {
    st_game *g=st_create();
    st_diagnostic issue;
    const st_code body[]={{"return",0,0,0}};
    CHECK(g && st_entity(g,1));
    CHECK(!st_field(g,"broken","unrecognized",0));
    CHECK(st_diagnostic_at(0,&issue) && !strcmp(issue.code,"compile.invalid"));
    CHECK(st_field(g,"value","int",17) && !st_expose(g,"value","value"));
    CHECK(!st_program(g,"after","Listener","Absent",body,1));
    CHECK(st_diagnostic_at(0,&issue) && !strcmp(issue.code,"compile.unknown_definition"));
    CHECK(!strcmp(issue.constraint,"Absent") && !strcmp(issue.operation,"Listener"));
    st_destroy(g);
}

static void probes(st_session *s) {
    const st_candidate batch[]={
        {"Unknown",NULL,0,0},{"Select",NULL,1,0},{"Start",NULL,0,2},{"Start",NULL,0,0}
    };
    st_diagnostic d[4];
    st_verdict v[4];
    CHECK(!st_probe(s,0,1,NULL,1,v) && !strcmp(st_error(),"missing candidate buffer"));
    CHECK(st_probe(s,0,1,batch+2,1,v) && v[0].status==ST_INVALID);
    for (int repeat=0;repeat<2;repeat++) {
        memset(d,1,sizeof(d));
        CHECK(st_probe_detailed(s,0,1,batch,4,v,d));
        CHECK(!strcmp(d[0].code,"input.unknown") && !strcmp(d[1].code,"input.arguments"));
        CHECK(!strcmp(d[2].code,"input.kind") && d[3].code[0]==0);
        for (int i=0;i<3;i++) {
            CHECK(v[i].status==ST_INVALID && !strcmp(d[i].outcome,"probe"));
            CHECK(!strcmp(d[i].input,batch[i].name) && d[i].actor==1);
        }
        CHECK(v[3].status==ST_ALLOWED && st_revision(s)==0 && st_size(s)==0);
        st_lookup_counts stats;
        CHECK(st_lookup_stats(s,&stats) && stats.retained==1);
        CHECK(stats.reused==(uint64_t)repeat && stats.evaluated==3+2*(uint64_t)repeat);
    }
}

static st_session *game(const char *scope) {
    st_game *g=st_create();
    CHECK(g && st_entity(g,1) && st_entity(g,2));
    CHECK(st_field(g,"score","int",19) && st_field(g,"hidden","int",8));
    CHECK(st_field(g,"owner","ref",2) && st_field(g,"sealed","int",43));
    CHECK(st_expose(g,"sealed","owner"));
    CHECK(st_expose(g,"score",scope));
    CHECK(st_declare(g,"procedure","Work","actor:id","void"));
    CHECK(st_declare(g,"command","Start","","event"));
    CHECK(st_declare(g,"command","Select","job:event","id"));
    CHECK(st_declare(g,"interrupt","Pass","","void"));
    CHECK(st_declare(g,"fact","A","","void") && st_declare(g,"fact","B","","void"));
    const st_code work[]={{"return",0,0,0}};
    const st_code start[]={{"emit","A",0,0},{"emit","B",0,0},{"emit","A",0,0},
        {"actor",0,0,0},{"actor",0,0,0},{"id",0,0,0},{"enqueue","Work",0,0},{"return",0,0,0}};
    const st_code select[]={{"actor",0,0,0},{"entities",0,0,0},{"arg","job",0,0},
        {"offer_for","assign",0,0},{"return",0,0,0}};
    const st_code pass[]={{"ref",0,0,2},{"transfer",0,0,0},{"return",0,0,0}};
    BODY("Work",work);
    BODY("Start",start);
    BODY("Select",select);
    BODY("Pass",pass);
    st_session *s=st_open(g);
    CHECK(s);
    st_destroy(g);
    return s;
}

static void history(st_session *s, st_event through) {
    const char *names[]={"B","A","B","A"};
    st_event pair[2], middle, tail[3]={11,22,33};
    uint32_t n;
    const st_node *nodes=NULL;
    CHECK(!st_record(s,"Missing","Item",&nodes,&n) && !strcmp(st_error(),"unknown record"));
    CHECK(!st_recent(s,NULL,1,through,tail,3,&n) && !strcmp(st_error(),"expected event names"));
    CHECK(!st_recent(s,names,0,through,tail,3,&n) && !strcmp(st_error(),"expected event names"));
    CHECK(!st_recent(s,names,4,INT32_MIN,tail,3,&n) && !strcmp(st_error(),"invalid event handle"));
    CHECK(tail[0]==11 && tail[1]==22 && tail[2]==33);
    st_work_info info;
    int32_t actor=37;
    CHECK(!st_work(s,through,&info,&actor,0) && !strcmp(st_error(),"work buffer too small"));
    CHECK(actor==37 && st_work(s,through,&info,&actor,1) && actor==1);
    CHECK(st_events(s,"A",0,through,NULL,0,&n) && n==2);
    CHECK(!st_events(s,"A",0,through,tail,1,&n) && n==2 && tail[0]==11);
    CHECK(st_events(s,"A",0,through,pair,2,&n) && n==2);
    CHECK(st_events(s,"A",pair[0],pair[0],NULL,0,&n) && n==0);
    CHECK(st_events(s,"B",pair[0],pair[1],&middle,1,&n) && n==1);
    CHECK(st_recent(s,names,4,pair[1],NULL,0,&n) && n==3);
    CHECK(st_recent(s,names,4,pair[1],tail,2,&n) && n==3);
    CHECK(tail[0]==middle && tail[1]==pair[1] && tail[2]==33);
    CHECK(st_recent(s,names,4,middle,tail,3,&n) && n==2);
    CHECK(tail[0]==pair[0] && tail[1]==middle && tail[2]==33);
}

static uint64_t inspect(st_session *s, int viewer, st_event job) {
    st_event linked=1, resolving=1;
    st_offer q;
    CHECK(st_pending(s,viewer,&q) && q.id && q.revision==st_revision(s));
    CHECK(st_pending_kind(s,viewer)==ST_REF_LIST && st_pending_requirement(s,viewer)==ST_MUST);
    CHECK(st_pending_work(s,viewer,&linked) && linked==job);
    CHECK(st_resolving_work(s,&resolving) && !resolving);
    uint64_t request=q.id;
    int other=3-viewer;
    CHECK(st_pending(s,other,&q) && !q.id && !q.list && !q.name && !q.revision);
    CHECK(st_pending_work(s,other,&linked) && linked==0);
    CHECK(st_pending_kind(s,other)==ST_VALUE && st_pending_requirement(s,other)==ST_NO_REQUEST);
    st_field_read rows[]={{viewer,"score",0,0},{other,"score",1,99},{viewer,"hidden",1,99},{90,"score",1,99}};
    CHECK(st_project_many(s,viewer,rows,4));
    CHECK(rows[0].visible && rows[0].value==19);
    for (int i=1;i<4;++i) CHECK(!rows[i].visible && !rows[i].value);
    return request;
}

static void same(st_session *s, const char *data, uint32_t n) {
    char *copy=malloc(n);
    uint32_t length;
    CHECK(copy && st_save(s,copy,n,&length) && length==n);
    CHECK(!memcmp(copy,data,n));
    free(copy);
}

static void invalid(st_session *s, char *data, uint32_t n) {
    st_session *other=game("*");
    CHECK(!st_restore(other,data,n) && strstr(st_error(),"catalog mismatch"));
    CHECK(st_revision(other)==0);
    st_close(other);
    CHECK(!st_restore(s,data,23) && strstr(st_error(),"size"));
    CHECK(!st_restore(s,data,n-1) && strstr(st_error(),"checksum"));
    data[n/2]^=1;
    CHECK(!st_restore(s,data,n) && strstr(st_error(),"checksum"));
    data[n/2]^=1;
    data[0]^=1;
    CHECK(!st_restore(s,data,n) && strstr(st_error(),"version"));
    data[0]^=1;
    same(s,data,n);
}

static void searches(st_session *s, st_event work) {
    int32_t ids[2]={17,21};
    st_event end,selected=11;
    uint32_t n;
    CHECK(st_entities(s,NULL,0,&n) && n==2);
    CHECK(!st_entities(s,ids,1,&n) && n==2 && ids[0]==17);
    CHECK(st_entities(s,ids,2,&n) && n==2 && ids[0]==1 && ids[1]==2);
    ids[0]=17;
    CHECK(!st_find(s,"score",19,"owner",2,ids,1,&n) && n==2 && ids[0]==17);
    CHECK(st_find(s,"score",19,"owner",2,ids,2,&n) && n==2 && ids[0]==1 && ids[1]==2);
    CHECK(st_event_at(s,st_size(s),&end));
    CHECK(!st_events_by(s,"Select","job",work,0,end,&selected,0,&n) && n==1 && selected==11);
    CHECK(st_events_by(s,"Select","job",work,0,end,&selected,1,&n) && n==1);
    CHECK(st_events_by(s,"Select","job",work,selected,end,NULL,0,&n) && n==0);
}

static void resume(st_session *s, st_event work, uint64_t prompt) {
    uint32_t n,len;
    CHECK(st_save(s,NULL,0,&n) && n>24);
    char *data=malloc(n);
    CHECK(data && !st_save(s,data,n-1,&len) && len==n);
    CHECK(st_save(s,data,n,&len) && len==n);
    invalid(s,data,n);
    st_session *fresh=game("self");
    st_session *copy=st_restore(fresh,data,n);
    st_close(fresh);
    CHECK(copy && inspect(copy,2,work)==prompt);
    int32_t out;
    CHECK(!st_answer(copy,2,1,prompt,1,&out));
    CHECK(!st_answer(copy,3,1,prompt,1,&out));
    CHECK(!st_decline(copy,3,2,prompt,&out));
    same(copy,data,n);
    CHECK(st_answer(copy,3,2,prompt,1,&out) && out==1);
    searches(copy,work);
    CHECK(st_revision(copy)==4 && st_pending_requirement(copy,2)==ST_NO_REQUEST);
    same(s,data,n);
    free(data);
    st_session *replay=st_replay(copy,0);
    CHECK(replay && st_save(copy,NULL,0,&n));
    data=malloc(n);
    CHECK(data && st_save(copy,data,n,&len) && len==n);
    same(replay,data,n);
    free(data);
    st_close(replay);
    st_close(copy);
}

int main(void) {
    CHECK(!st_revision(NULL) && !st_size(NULL));
    malformed_catalog();
    st_session *s=game("self");
    probes(s);
    st_event work;
    int32_t out;
    CHECK(!st_project(s,1,1,"sealed",&out));
    CHECK(st_project(s,2,1,"sealed",&out) && out==43);
    CHECK(st_submit(s,0,1,"Start",NULL,0,&work));
    history(s,work);
    CHECK(st_submit(s,1,1,"Select",&work,1,&out));
    uint64_t prompt=inspect(s,1,work);
    CHECK(st_submit(s,2,1,"Pass",NULL,0,&out));
    CHECK(inspect(s,2,work)==prompt);
    resume(s,work,prompt);
    st_close(s);
    return 0;
}
