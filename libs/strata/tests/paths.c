// A native host can check the frozen program without access to any source
// declarations. A literal key survives evaluation of the later arguments.
#include "strata.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CHECK(x) do { if (!(x)) { fprintf(stderr,"%d: %s (%s)\n",__LINE__,#x,st_error()); exit(1); } } while (0)

static st_session *catalog(void) {
    st_game *g=st_create();
    CHECK(g && st_entity(g,1));
    CHECK(st_declare(g,"ability","Chosen","a:int","void"));
    CHECK(st_declare(g,"ability","Other","a:int","void"));
    CHECK(st_declare(g,"command","Select","","void"));
    CHECK(st_route(g,"Options",0,"Chosen") && st_route(g,"Options",1,"Other"));
    const st_code body[]={{"return",0,0,0}};
    CHECK(st_program(g,"body","Chosen","Chosen",body,1));
    CHECK(st_program(g,"body","Other","Other",body,1));
    const st_code select[]={
        {"int",0,0,0},{"actor",0,0,0},{"int",0,0,1},{"int",0,0,2},{"add",0,0,0},
        {"enqueue_by","Options",0,0},{"drop",0,0,0},
        {"int",0,0,-4},{"int",0,0,1},{"dispatch","Options",0,0},{"return",0,0,0}
    };
    CHECK(st_program(g,"body","Select","Select",select,sizeof(select)/sizeof(*select)));
    st_session *s=st_open(g);
    st_destroy(g);
    CHECK(s);
    return s;
}

// The same literal route can be legal recursive code or an invalid
// nonrecursive declaration. The native host needs no Lua source for either.
static void cycles(int forbid) {
    st_game *g=st_create();
    CHECK(g && st_entity(g,1));
    CHECK(st_declare(g,"query","Ask","","bool"));
    CHECK(st_declare(g,"query","Again","","bool"));
    CHECK(st_route(g,"Answers",3,"Again"));
    if (forbid) {
        CHECK(st_nonrecursive(g,"Ask"));
        CHECK(!st_nonrecursive(g,"Ask"));
    }
    const st_code ask[]={{"int",0,0,3},{"dispatch","Answers",0,0},{"return",0,0,0}};
    const st_code again[]={{"call","Ask",0,0},{"return",0,0,0}};
    CHECK(st_program(g,"body","Ask","Ask",ask,3));
    CHECK(st_program(g,"body","Again","Again",again,2));
    st_session *s=st_open(g);
    if (forbid) {
        st_diagnostic d;
        CHECK(!s && st_diagnostic_at(0,&d));
        CHECK(!strcmp(d.code,"compile.recursive_call") && !strcmp(d.operation,"Ask"));
        CHECK(!strcmp(d.constraint,"Again") && strstr(d.message,"Ask -> Again -> Ask"));
    }
    st_destroy(g);
    if (forbid) return;
    st_path_issue rows[2];
    uint32_t n=0;
    CHECK(s && st_check_paths(s,NULL,0,&n) && n==2);
    CHECK(st_check_paths(s,rows,n,&n) && n==2);
    CHECK(rows[0].kind==ST_QUERY_CYCLE_EDGE && rows[1].kind==ST_QUERY_CYCLE_EDGE);
    CHECK(!strcmp(rows[0].constraint,rows[1].operation));
    CHECK(!strcmp(rows[1].constraint,rows[0].operation));
    st_close(s);
}

// A frozen catalog can report facts before play without retaining the
// authoring handle. The unselected alternative must never appear.
static void consequences(void) {
    st_game *g = st_create();
    CHECK(g && st_entity(g, 1));
    CHECK(st_declare(g, "command", "Scan", "", "void"));
    CHECK(st_declare(g, "procedure", "Read", "", "void"));
    CHECK(st_declare(g, "procedure", "Skip", "", "void"));
    CHECK(st_declare(g, "fact", "Located", "", "void"));
    CHECK(st_declare(g, "fact", "Skipped", "", "void"));
    CHECK(st_route(g, "Sensor", 0, "Read"));
    CHECK(st_route(g, "Sensor", 1, "Skip"));

    const st_code scan[] = {{"int",0,0,0}, {"dispatch","Sensor",0,0}, {"return",0,0,0}};
    const st_code read[] = {{"emit","Located",0,0}, {"return",0,0,0}};
    const st_code skip[] = {{"emit","Skipped",0,0}, {"return",0,0,0}};
    CHECK(st_program(g, "body", "Scan", "Scan", scan, 3));
    CHECK(st_program(g, "body", "Read", "Read", read, 2));
    CHECK(st_program(g, "body", "Skip", "Skip", skip, 2));

    st_session *s = st_open(g);
    CHECK(s);
    st_destroy(g);

    uint32_t n = 0;
    const char *name = NULL;
    CHECK(st_produces(s, "Scan", NULL, 0, &n) && n == 1);
    CHECK(!st_produces(s, "Scan", &name, 0, &n) && name == NULL);
    CHECK(st_produces(s, "Scan", &name, 1, &n) && n == 1);
    CHECK(!st_produces(s, "Located", NULL, 0, &n));
    CHECK(!st_produces(s, "Missing", NULL, 0, &n));
    CHECK(!strcmp(name, "Located"));

    st_consequence edges[2] = {0};
    CHECK(st_consequences(s, "Scan", NULL, 0, &n) && n == 2);
    CHECK(!st_consequences(s, "Scan", edges, 1, &n) && !edges[0].owner);
    CHECK(st_consequences(s, "Scan", edges, 2, &n) && n == 2);
    CHECK(!strcmp(edges[0].owner, "Scan") && !strcmp(edges[0].target, "Read"));
    CHECK(edges[0].instruction == 2 && !edges[0].after);
    CHECK(!strcmp(edges[1].owner, "Read") && !strcmp(edges[1].target, "Located"));
    CHECK(!st_consequences(s, "Located", NULL, 0, &n));
    CHECK(st_size(s) == 0 && st_revision(s) == 0);
    st_close(s);
}

int main(void) {
    consequences();
    cycles(0);
    cycles(1);
    st_session *s=catalog();
    uint32_t n=0;
    st_path_issue rows[2];
    CHECK(!st_check_paths(NULL,NULL,0,&n));
    CHECK(!st_check_paths(s,NULL,0,NULL));
    CHECK(st_check_paths(s,NULL,0,&n) && n==2);
    CHECK(!st_check_paths(s,rows,1,&n) && n==2);
    CHECK(st_check_paths(s,rows,2,&n) && n==2);
    CHECK(rows[0].kind==ST_MISSING_ROUTE_KEY && rows[0].key==-4);
    CHECK(!strcmp(rows[0].operation,"Select") && !strcmp(rows[0].constraint,"Options"));
    CHECK(rows[1].kind==ST_UNREACHABLE_ABILITY && !strcmp(rows[1].operation,"Other"));
    CHECK(st_size(s)==0 && st_revision(s)==0);
    st_close(s);
    return 0;
}
