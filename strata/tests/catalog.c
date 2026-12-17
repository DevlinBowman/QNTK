// Prove native record ownership and pending identity without Lua. The caller can free the
// setup catalog before inspecting a definition or revisiting the original queued effect.
#include "strata.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CHECK(x) do { if (!(x)) { fprintf(stderr, "failure at line %d: %s\n", __LINE__, st_error()); return 1; } } while (0)

static int program(st_game *g) {
    const st_code deliver[] = {{"return",0,0,0}};
    const st_code submit[] = {{"actor",0,0,0},{"enqueue","Delivery",0,0},{"return",0,0,0}};
    const st_code resolve[] = {{"arg","work",0,0},{"resolve_at",0,0,0},{"return",0,0,0}};
    CHECK(st_entity(g,1));
    CHECK(st_declare(g,"procedure","Delivery","","void"));
    CHECK(st_declare(g,"command","Push","","event"));
    CHECK(st_declare(g,"command","Run","work:event","void"));
    const st_code missing[]={{"actor",0,0,0},{"call","Permanent",0,0}};
    st_diagnostic issue;
    CHECK(!st_program(g,"after","CheckSubject","Delivery",missing,2));
    CHECK(st_diagnostic_at(0,&issue) && !strcmp(issue.code,"compile.unknown_definition"));
    CHECK(!strcmp(issue.stage,"compile") && !strcmp(issue.operation,"CheckSubject"));
    CHECK(!strcmp(issue.constraint,"Permanent") && issue.instruction==2 && !issue.attempt);
    CHECK(st_program(g,"body","Delivery","Delivery",deliver,1));
    CHECK(!st_diagnostic_at(0,&issue));
    CHECK(st_program(g,"body","Push","Push",submit,3));
    CHECK(st_program(g,"body","Run","Run",resolve,3));
    return 0;
}

static int membership(void) {
    st_game *g=st_create();
    const st_code store[]={{"actor",0,0,0},{"empty",0,0,0},{"ref",0,0,2},
        {"append",0,0,0},{"set","Pack",0,0},{"return",0,0,0}};
    const st_code owners[]={{"ref",0,0,2},{"owners","Pack",0,0},{"return",0,0,0}};
    const st_code contains[]={{"actor",0,0,0},{"ref",0,0,2},{"has_member","Pack",0,0},{"return",0,0,0}};
    CHECK(g && st_entity(g,1) && st_entity(g,2));
    CHECK(st_field(g,"Pack","list",0) && st_field(g,"Age","int",0));
    CHECK(!st_membership(g,"Age","Location",1) && !st_membership(g,"Pack","Location",-1));
    CHECK(st_membership(g,"Pack","Location",1) && !st_membership(g,"Pack","",0));
    CHECK(st_declare(g,"command","Store","","void"));
    CHECK(st_declare(g,"query","Owners","","list"));
    CHECK(st_declare(g,"query","Contains","","bool"));
    CHECK(st_program(g,"body","Store","Store",store,6));
    CHECK(st_program(g,"body","Owners","Owners",owners,3));
    CHECK(st_program(g,"body","Contains","Contains",contains,4));
    st_session *s=st_open(g);
    st_destroy(g);
    uint32_t n;
    int32_t result;
    CHECK(s && st_submit(s,0,1,"Store",NULL,0,&result));
    CHECK(!st_submit(s,1,2,"Store",NULL,0,&result));
    CHECK(st_query_items(s,1,"Owners",NULL,0,&result,1,&n) && n==1 && result==1);
    CHECK(st_query(s,1,"Contains",NULL,0,&result) && result==1);
    CHECK(st_query(s,2,"Contains",NULL,0,&result) && result==0);
    st_close(s);
    return 0;
}

// A zero scalar is a supplied value. Only a decline skips the scoped store.
static int responses(void) {
    st_game *g = st_create();
    const st_code bid[] = {
        {"int",0,0,-1},{"let","result",0,0},
        {"actor",0,0,0},{"int",0,0,0},{"int",0,0,4},{"prompt","bid",0,0},
        {"provided","offer",0,0},{"local","offer",0,0},{"assign","result",0,0},{"end",0,0,0},
        {"local","result",0,0},{"return",0,0,0},
    };
    CHECK(g && st_entity(g,1) && st_entity(g,2));
    CHECK(st_declare(g,"command","Bid","","int"));
    CHECK(st_program(g,"body","Bid","Bid",bid,sizeof(bid)/sizeof(*bid)));
    st_session *s = st_open(g);
    st_destroy(g);
    int32_t n;
    st_offer q;
    CHECK(s && st_submit(s,0,1,"Bid",NULL,0,&n));
    CHECK(st_pending_requirement(s,2)==ST_NO_REQUEST && st_pending_requirement(s,1)==ST_MAY);
    CHECK(st_pending(s,1,&q) && q.id && q.low==0 && q.high==4);
    CHECK(!st_decline(s,q.revision,2,q.id,&n));
    CHECK(st_decline(s,q.revision,1,q.id,&n) && n==-1);
    CHECK(st_pending_requirement(s,1)==ST_NO_REQUEST);
    CHECK(st_submit(s,2,1,"Bid",NULL,0,&n) && st_pending(s,1,&q));
    CHECK(st_answer(s,q.revision,1,q.id,0,&n) && n==0);
    st_close(s);
    return 0;
}

// Failed validation must not create an empty collection in the fingerprint.
static int rejected_scope(void) {
    st_game *g=st_create();
    CHECK(g && st_entity(g,1));
    st_session *before=st_open(g);
    uint32_t n;
    CHECK(before && st_save(before,NULL,0,&n));
    char *data=malloc(n);
    CHECK(data && st_save(before,data,n,&n));
    CHECK(!st_define_record(g,"Takeback","broken",NULL,0));
    st_session *after=st_open(g);
    CHECK(after);
    st_session *restored=st_restore(after,data,n);
    CHECK(restored);
    free(data);
    st_close(restored);
    st_close(after);
    st_close(before);
    st_destroy(g);
    return 0;
}

int main(void) {
    CHECK(!rejected_scope());
    CHECK(responses()==0);
    CHECK(!membership());
    st_game *g=st_create();
    char text[]="Draw";
    st_node definition[]={{0,ST_TABLE,"actions",NULL,0,0},{1,ST_TEXT,NULL,text,1,0}};
    CHECK(g && !program(g));
    CHECK(st_define_record(g,"Ability","sample",definition,2));
    CHECK(!st_define_record(g,"Ability","sample",definition,2));
    definition[1].parent=2;
    CHECK(!st_define_record(g,"Ability","broken",definition,2));
    text[0]='X';
    st_session *s=st_open(g);
    st_destroy(g);
    CHECK(s);
    uint32_t n;
    const char *key;
    const st_node *nodes;
    CHECK(st_record_keys(s,"Ability",NULL,0,&n) && n==1);
    CHECK(st_record_keys(s,"Ability",&key,1,&n) && !strcmp(key,"sample"));
    CHECK(st_record(s,"Ability",key,&nodes,&n) && n==2);
    CHECK(nodes[1].parent==1 && !strcmp(nodes[1].text,"Draw"));
    st_event work,other,end,completion;
    int32_t result;
    CHECK(st_submit(s,0,1,"Push",NULL,0,&work));
    CHECK(st_submit(s,1,1,"Push",NULL,0,&other) && work!=other);
    st_work_info info;
    CHECK(st_work(s,work,&info,NULL,0) && info.depth==2 && !strcmp(info.name,"Delivery"));
    CHECK(st_submit(s,2,1,"Run",&work,1,&result));
    CHECK(!st_submit(s,3,1,"Run",&work,1,&result));
    CHECK(st_event_at(s,st_size(s),&end));
    CHECK(st_events(s,"Delivery",work,end,&completion,1,&n) && n==1);
    CHECK(!st_events(s,"Delivery",work,end,&completion,0,&n));
    const char *names[]={"Delivery","Delivery"};
    CHECK(st_recent(s,names,2,end,NULL,0,&n) && n==1);
    CHECK(!st_recent(s,names,2,end,NULL,1,&n));
    CHECK(st_submit(s,3,1,"Run",&other,1,&result));
    st_event latest;
    CHECK(st_recent(s,names,2,end,&latest,1,&n) && n==1 && latest==completion);
    CHECK(st_event_at(s,st_size(s),&end));
    CHECK(st_recent(s,names,2,end,&latest,1,&n) && n==2 && latest!=completion);
    st_close(s);
    return 0;
}
