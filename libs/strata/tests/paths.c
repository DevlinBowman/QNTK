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

int main(void) {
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
