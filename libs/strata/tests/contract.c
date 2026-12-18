// Prove that a C application can author and play an unrelated ruleset without linking a script runtime.
#include "strata.h"
#include <stdio.h>
#include <string.h>

#define VERIFY(x) do { if (!(x)) { fprintf(stderr, "%s failed at %d\n", #x, __LINE__); return 1; } } while (0)

static int author(st_game *g) {
    const st_code steps[] = {
        {"actor", 0, 0, 0}, {"actor", 0, 0, 0}, {"get", "counter", 0, 0},
        {"arg", "delta", 0, 0}, {"add", 0, 0, 0}, {"set", "counter", 0, 0},
        {"actor", 0, 0, 0}, {"get", "counter", 0, 0}, {"return", 0, 0, 0},
    };
    VERIFY(st_entity(g, 7));
    VERIFY(st_field(g, "counter", "int", 0));
    VERIFY(st_declare(g, "command", "Count", "delta:int", "int"));
    VERIFY(st_program(g, "body", "Count", "Count", steps, sizeof(steps) / sizeof(*steps)));
    const char *kind, *name, *params, *result;
    VERIFY(st_count(g) == 1);
    VERIFY(st_describe(g, 0, &kind, &name, &params, &result));
    VERIFY(!strcmp(kind, "command") && !strcmp(name, "Count"));
    VERIFY(!strcmp(params, "delta:int") && !strcmp(result, "int"));
    const st_code roster[] = {{"entities", 0, 0, 0}, {"return", 0, 0, 0}};
    VERIFY(st_declare(g, "query", "Roster", "", "list"));
    VERIFY(st_program(g, "body", "Roster", "Roster", roster, 2));
    return 0;
}

static int author_history(st_game *g) {
    const st_code steps[] = {
        {"int", 0, 0, 0}, {"let", "sum", 0, 0},
        {"opening", 0, 0, 0}, {"cursor", 0, 0, 0}, {"events", "Count", "pos", 0},
        {"local", "pos", 0, 0}, {"publisher", 0, 0, 0},
        {"actor", 0, 0, 0}, {"id", 0, 0, 0}, {"eq", 0, 0, 0}, {"if", 0, 0, 0},
        {"local", "sum", 0, 0}, {"local", "pos", 0, 0}, {"event_arg", "Count", "delta", 0},
        {"add", 0, 0, 0}, {"assign", "sum", 0, 0}, {"end", 0, 0, 0}, {"end", 0, 0, 0},
        {"local", "sum", 0, 0}, {"return", 0, 0, 0},
    };
    VERIFY(st_declare(g, "query", "Sum", "", "int"));
    VERIFY(st_program(g, "body", "Sum", "Sum", steps, sizeof(steps) / sizeof(*steps)));
    return 0;
}

static int author_ability(st_game *g) {
    const st_code raw[] = {{"controller",0,0,0}, {"get","counter",0,0}, {"return",0,0,0}};
    const st_code body[] = {{"call","Sum",0,0}, {"return",0,0,0}};
    const st_code run[] = {{"call","Review",0,0}, {"return",0,0,0}};
    int32_t exported;
    VERIFY(st_declare(g, "ability", "Review", "", "int"));
    VERIFY(!st_program(g, "body", "Review", "Review", raw, 3));
    VERIFY(!st_program(g, "body", "Review", "Review", body, 2));
    VERIFY(st_is_exported(g, "Sum", &exported) && !exported);
    VERIFY(!st_export(g, "Count") && st_export(g, "Sum"));
    VERIFY(st_is_exported(g, "Sum", &exported) && exported);
    VERIFY(st_program(g, "body", "Review", "Review", body, 2));
    VERIFY(st_declare(g, "command", "Run", "", "int"));
    VERIFY(st_program(g, "body", "Run", "Run", run, 2));
    return 0;
}

static int author_effect(st_game *g) {
    const st_code effect[] = {{"controller",0,0,0}, {"arg","n",0,0}, {"set","counter",0,0},
        {"publication",0,0,0}, {"arg","n",0,0}, {"emit","Changed",0,0}, {"end",0,0,0},
        {"int",0,0,1}, {"group_member",0,0,0}, {"return",0,0,0}};
    const st_code use[] = {{"arg","n",0,0}, {"call","SetCount",0,37}, {"return",0,0,0}};
    const st_code submit[] = {{"arg","n",0,0}, {"call","Adjust",0,0}, {"return",0,0,0}};
    const st_code read[] = {{"arg","receipt",0,0}, {"event_arg","Changed","n",0}, {"return",0,0,0}};
    VERIFY(st_declare(g, "fact", "Changed", "n:int", "void"));
    VERIFY(st_declare(g, "procedure", "SetCount", "n:int", "event"));
    VERIFY(st_declare(g, "ability", "Adjust", "n:int", "event"));
    VERIFY(st_declare(g, "command", "Act", "n:int", "event"));
    VERIFY(st_declare(g, "query", "Amount", "receipt:event", "int"));
    VERIFY(!st_scope(g, "Adjust", "action") && !st_scope(g, "Amount", "chain"));
    VERIFY(!st_scope(g, "SetCount", "unknown") && st_scope(g, "SetCount", "action"));
    VERIFY(!st_scope(g, "SetCount", "chain"));
    VERIFY(st_export(g, "SetCount"));
    VERIFY(!st_program(g, "body", "Adjust", "Adjust", effect, sizeof(effect)/sizeof(*effect)));
    VERIFY(!st_program(g, "before", "Override", "Adjust", use, 3));
    VERIFY(st_program(g, "body", "SetCount", "SetCount", effect, sizeof(effect)/sizeof(*effect)));
    VERIFY(st_program(g, "body", "Adjust", "Adjust", use, 3));
    VERIFY(st_program(g, "body", "Act", "Act", submit, 3));
    VERIFY(st_program(g, "body", "Amount", "Amount", read, 3));
    return 0;
}

static int inspect_roster(st_session *s) {
    uint32_t size = 0;
    int32_t out = -1;
    VERIFY(st_query_items(s, 7, "Roster", NULL, 0, NULL, 0, &size) && size == 1);
    VERIFY(!st_query_items(s, 7, "Roster", NULL, 0, &out, 0, &size) && out == -1);
    VERIFY(st_query_items(s, 7, "Roster", NULL, 0, &out, 1, &size) && out == 7);
    VERIFY(!st_query(s, 7, "Roster", NULL, 0, &out));
    VERIFY(!st_query_items(s, 7, "Count", NULL, 0, &out, 1, &size));
    VERIFY(st_revision(s) == 0 && st_size(s) == 0);
    return 0;
}

static int inspect_decisions(st_session *s) {
    int32_t zero = 0, one = 1, value = 9;
    const st_candidate proposals[] = {
        {"Try", &zero, 1, 0}, {"Try", &one, 1, 0}, {"Try", NULL, 0, 0},
        {"Count", &one, 1, 0}, {"Try", &one, 1, 1},
    };
    st_verdict results[5], bounce;
    st_diagnostic reports[5], last;
    VERIFY(st_probe(s, 0, 7, NULL, 0, NULL));
    VERIFY(!st_probe(s, 1, 7, proposals, 5, results));
    VERIFY(!st_probe(s, 0, 7, proposals, 5, NULL));
    VERIFY(st_probe(s, 0, 7, proposals, 5, results));
    VERIFY(results[0].status == ST_BLOCKED && !strcmp(results[0].reason,"positive"));
    VERIFY(results[1].status == ST_ALLOWED && results[2].status == ST_INVALID);
    VERIFY(results[3].status == ST_ALLOWED && results[4].status == ST_INVALID);
    VERIFY(st_probe_detailed(s, 0, 7, proposals, 5, results, reports));
    VERIFY(!strcmp(reports[0].code,"rule.refused") && !strcmp(reports[0].outcome,"probe"));
    VERIFY(!reports[1].code[0] && !strcmp(reports[2].code,"input.arguments"));
    VERIFY(!st_diagnostic_at(0,&last));
    VERIFY(st_try_submit(s, 0, 7, "Try", &zero, 1, &value, &bounce));
    VERIFY(st_diagnostic_at(0,&last) && last.attempt && last.actor==7 && last.instruction);
    VERIFY(!strcmp(last.parameter,"n") && !strcmp(last.outcome,"rolled_back"));
    VERIFY(value == 0 && bounce.status == ST_BLOCKED && !strcmp(bounce.operation,"Try"));
    VERIFY(!strcmp(bounce.parameter,"n") && !bounce.requested && !bounce.effective);
    VERIFY(!st_submit(s, 0, 7, "Try", &zero, 1, &value) && !strcmp(st_error(),"positive"));
    VERIFY(!st_try_submit(s, 0, 7, "Try", &one, 1, &value, NULL));
    VERIFY(st_revision(s) == 0 && st_size(s) == 0);
    return 0;
}

static int inspect_context(st_session *s, st_event event) {
    st_context c;
    st_event member;
    VERIFY(st_event_context(s, event, &c) && c.ordinal == 1 && c.count == 1);
    VERIFY(c.action && c.chain && c.action_finish && c.chain_finish);
    uint64_t pos;
    st_row opening;
    VERIFY(st_event_position(s,c.action,&pos) && st_read(s,pos,&opening) && opening.before==37);
    VERIFY(st_event_position(s,c.chain,&pos) && st_read(s,pos,&opening) && opening.before==0);
    VERIFY(st_group_member(s, c.publication, 1, &member) && member == event);
    VERIFY(!st_group_member(s, c.publication, 2, &member));
    VERIFY(!st_event_context(s, 1, &c) && !st_event_context(s, event, NULL));
    return 0;
}

static int author_routes(st_game *g) {
    const st_code read[] = {{"int",0,0,11},{"dispatch","Inspect",0,0},{"return",0,0,0}};
    VERIFY(st_route(g,"Inspect",11,"Sum"));
    VERIFY(!st_route(g,"Inspect",11,"Sum"));
    VERIFY(!st_route(g,"Inspect",22,"Roster"));
    VERIFY(!st_route(g,"Inspect",22,"Count"));
    VERIFY(st_declare(g,"query","InspectTotal","","int"));
    VERIFY(st_program(g,"body","InspectTotal","InspectTotal",read,3));
    return 0;
}

int main(void) {
    st_game *g = st_create();
    VERIFY(g && author(g) == 0 && author_history(g) == 0);
    VERIFY(author_ability(g) == 0 && author_effect(g) == 0);
    const st_code guard[] = {{"int",0,0,0}, {"arg","n",0,0}, {"lt",0,0,0},
        {"require","positive","n",0}, {"return",0,0,0}};
    VERIFY(st_declare(g, "command", "Try", "n:int", "void"));
    VERIFY(st_program(g, "body", "Try", "Try", guard, 5));
    VERIFY(author_routes(g) == 0);
    st_session *s = st_open(g);
    st_destroy(g);
    VERIFY(s && inspect_roster(s) == 0 && inspect_decisions(s) == 0);
    int32_t n = 8, result = 0;
    VERIFY(st_submit(s, 0, 7, "Count", &n, 1, &result) && result == 8);
    st_row row;
    VERIFY(st_read(s, 2, &row));
    VERIFY(row.subject == 7 && row.parent == 1 && row.before == 0 && row.after == 8);
    VERIFY(!st_submit(s, 0, 7, "Count", &n, 1, &result));
    VERIFY(!strcmp(st_error(), "stale revision"));
    n = INT32_MAX;
    VERIFY(!st_submit(s, 1, 7, "Count", &n, 1, &result));
    VERIFY(!strcmp(st_error(), "integer overflow"));
    VERIFY(st_revision(s) == 1 && st_size(s) == 3);
    VERIFY(st_at(s, 3, 7, "counter", &result) && result == 8);
    VERIFY(!st_at(s, 4, 7, "counter", &result));
    VERIFY(!st_read(s, 0, &row));
    VERIFY(!st_argument(s, 1, 1, &result));
    VERIFY(st_query(s, 7, "Sum", NULL, 0, &result) && result == 8);
    VERIFY(st_query(s, 7, "InspectTotal", NULL, 0, &result) && result == 8);
    VERIFY(st_revision(s) == 1 && st_size(s) == 3);
    st_event event;
    uint64_t position;
    VERIFY(st_event_at(s, 3, &event) && event != 0);
    VERIFY(st_event_position(s, event, &position) && position == 3);
    VERIFY(!st_event_at(s, 4, &event));
    VERIFY(!st_event_position(s, 3, &position));
    VERIFY(!st_submit(s, 1, 7, "Review", NULL, 0, &result));
    VERIFY(st_submit(s, 1, 7, "Run", NULL, 0, &result) && result == 8);
    n = 12;
    VERIFY(st_submit(s, 2, 7, "Act", &n, 1, &event));
    VERIFY(inspect_context(s, event) == 0);
    VERIFY(st_event_position(s, event, &position) && st_read(s, position, &row));
    VERIFY(!strcmp(row.kind, "fact") && !strcmp(row.name, "Changed"));
    VERIFY(st_query(s, 7, "Amount", &event, 1, &result) && result == n);
    VERIFY(st_at(s, position, 7, "counter", &result) && result == n);
    st_close(s);
    return 0;
}
