// Strata is the only interface needed by trusted authors and headless hosts.
// Calls copy their inputs. Row strings expire on successful submit or close. Definition strings live until destroy.
#ifndef STRATA_H
#define STRATA_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

typedef struct st_game st_game;
typedef struct st_session st_session;

typedef struct {
    const char *op;
    const char *name;
    const char *member;
    int32_t value; // For call, emit or publish in a program body, an optional positive caller-local site. Zero means absent.
} st_code;

typedef struct {
    uint64_t position, revision, parent, reference;
    int32_t actor, subject, before, after; // On begin or fact, before holds the retained direct site or zero.
    const char *kind, *name, *member;
    uint32_t argc;
} st_row;

// Mutators and reads return 1 on success, 0 on failure. Constructors return NULL on failure.
// Read the thread-local error immediately after failure. Never throw across the ABI.
const char *st_error(void);
st_game *st_create(void);
void st_destroy(st_game *);
/* Register distinct live members. Empty group permits sharing, zero capacity uses the list limit. */
int st_membership(st_game *, const char *field, const char *exclusive, int32_t capacity);
/* Boolean self-claims and conditional totality share the ordered membership index. */
int st_claim(st_game *, const char *field, const char *group);
int st_require_membership(st_game *, const char *flag, const char *group);
int st_field(st_game *, const char *name, const char *type, int32_t initial);
int st_entity(st_game *, int32_t id);
int st_seed(st_game *, int32_t id, const char *field, int32_t value);

// Inert catalog rows are trees in parent-before-child order. Parent 0 denotes the root table.
// A null key selects a numeric index. Borrowed buffers remain valid while the session is open.
enum { ST_TABLE, ST_TEXT, ST_INTEGER, ST_BOOLEAN };
typedef struct {
    uint32_t parent, kind;
    const char *key, *text;
    int32_t index, value;
} st_node;
// Declare a correction scope after fields and signatures, before its uses.
// The validated scope publishes its own detached Takeback inspection row.
int st_define_takeback(st_game *, const char *id, const st_node *, uint32_t count);
int st_define_record(st_game *, const char *collection, const char *id, const st_node *, uint32_t count);
int st_record_keys(const st_session *, const char *collection, const char **keys, uint32_t capacity, uint32_t *count);
int st_record(const st_session *, const char *collection, const char *id, const st_node **nodes, uint32_t *count);

// Declare every signature before submitting bodies. Signature syntax is "a:ref n:int".
// Kinds are command, interrupt, procedure, query, ability and fact. Facts have result void.
int st_declare(st_game *, const char *kind, const char *name, const char *signature, const char *result);
// Forbid synchronous re-entry of a query or procedure. Bound paths are
// checked at open. A computed dispatch is checked when it selects a target.
int st_nonrecursive(st_game *, const char *name);
// Label trusted procedures or commands "action" or "chain". Abilities always open a chain.
int st_scope(st_game *, const char *name, const char *role);
// Assign an operation to a positive priority tier for a pending-work query before attaching its body.
int st_rank(st_game *, const char *query, const char *operation, int32_t tier);
/* Register a typed dispatch alternative. Only trusted rule programs may select an alternative. */
int st_route(st_game *, const char *family, int32_t key, const char *definition);
// Export a trusted query or procedure before compiling ability bodies. All calls default to private.
// An ability can compose values and call exported operations. Trusted game code controls its entry.
int st_export(st_game *, const char *name);
int st_is_exported(const st_game *, const char *name, int32_t *out);
// A query may have read-only before rules to amend its local inputs. It cannot
// suspend, change world state, or run after rules.
int st_program(st_game *, const char *phase, const char *name, const char *on,
               const st_code *code, uint32_t count);
uint32_t st_count(const st_game *);
int st_describe(const st_game *, uint32_t index, const char **kind, const char **name,
                const char **signature, const char **result);

// Check all queries for cycles and trace work from commands and interrupts.
// Null output counts findings. Strings belong to the frozen session.
enum { ST_MISSING_ROUTE_KEY, ST_UNREACHABLE_ABILITY, ST_UNRANKED_WORK, ST_QUERY_CYCLE_EDGE };
// Each query cycle is a contiguous run of caller -> callee edges in
// operation and constraint. The last callee equals the first caller.
typedef struct {
    int32_t kind;
    const char *operation, *constraint, *via;
    int32_t key;
} st_path_issue;
int st_check_paths(const st_session *, st_path_issue *out, uint32_t capacity, uint32_t *count);

// All possible fact names within one command or procedure, in lexical order.
// Names belong to the frozen session. Pass null for the output to count.
int st_produces(const st_session *, const char *operation, const char **out, uint32_t capacity, uint32_t *count);

// Trusted structural inspection across nested scopes. One row per possible
// call or publication site and target. after is null for a body instruction.
typedef struct {
    const char *owner, *target, *after;
    uint32_t instruction;
} st_consequence;
int st_consequences(const st_session *, const char *operation, st_consequence *out,
                    uint32_t capacity, uint32_t *count);

// Open freezes an independent catalog. Fork shares immutable definitions and isolates play.
st_session *st_open(const st_game *);
st_session *st_fork(const st_session *);
void st_close(st_session *);
uint64_t st_revision(const st_session *);
int st_submit(st_session *, uint64_t expected_revision, int32_t actor, const char *command,
              const int32_t *values, uint32_t count, int32_t *result);

// Trusted decisions. Strings belong to the frozen catalog until session close.
// A parameter identifies requested and effective scalar values in the rejecting frame.
enum { ST_INVALID = 0, ST_ALLOWED = 1, ST_BLOCKED = 2, ST_WAITING = 3, ST_VETOED = 4 };
typedef struct {
    int32_t status, takeback;
    const char *operation, *reason, *parameter;
    int32_t requested, effective;
} st_verdict;
typedef struct {
    const char *name;
    const int32_t *values;
    uint32_t count;
    int32_t query; // 0 checks an actual command or interrupt, 1 evaluates a boolean query.
} st_candidate;

// One independent verdict per input at the same revision. No draft effects escape.
/* Trusted, owned evidence. Read immediately after the call, on the same thread.
   Up to eight reports are retained, newest first, replacing the oldest on overflow. */
typedef struct {
    uint64_t attempt, revision, request, instruction;
    int32_t work, batch, requested, effective;
    char parameter[257];
    int32_t actor, subject, owner, proposed_owner, chooser, minimum, eligible;
    char category[32], code[48], stage[32], outcome[24], policy[32];
    char input[257], operation[257], constraint[257], current[257], proposed[257], message[512];
} st_diagnostic;
int st_diagnostic_at(uint32_t offset, st_diagnostic *out);
int st_probe_detailed(st_session *, uint64_t expected, int32_t actor, const st_candidate *, uint32_t count,
                      st_verdict *out, st_diagnostic *reports);
int st_probe(st_session *, uint64_t expected, int32_t actor, const st_candidate *, uint32_t count,
             st_verdict *out);
// Diagnostics for this branch and revision only. Clearing the cache has no gameplay effects.
typedef struct { uint64_t revision, evaluated, reused, retained; } st_lookup_counts;
int st_lookup_stats(st_session *, st_lookup_counts *out);
int st_clear_lookups(st_session *);
// ST_VETOED commits the intervention and ends the void input without a result.
// These calls return 1 for a rule rejection with ST_BLOCKED and a zero result. API failures return 0.
int st_try_submit(st_session *, uint64_t expected, int32_t actor, const char *command,
                  const int32_t *values, uint32_t count, int32_t *result, st_verdict *out);
int st_try_answer(st_session *, uint64_t expected, int32_t actor, uint64_t request, int32_t choice,
                  int32_t *result, st_verdict *out);

// Decline consumes only an optional input. A missing value is never a numeric answer.
int st_try_decline(st_session *, uint64_t expected, int32_t actor, uint64_t request,
                   int32_t *result, st_verdict *out);

// Inspection and reconstruction are trusted host calls. Never expose list handles or raw history to viewers.
typedef struct {
    uint64_t id, revision;
    const char *name;
    // With ST_MAY, list == 0 and low > high mean only a decline is available.
    int32_t low, high, list;
} st_offer;
// Transfer trusted STRATA05 bytes in blocks. Callbacks return 1 for a full transfer.
// Supply the exact byte length for restore. Callbacks must not reenter the session.
typedef int (*st_sink)(void *, const char *, uint32_t);
typedef int (*st_source)(void *, char *, uint32_t);
int st_save_stream(st_session *, st_sink, void *context);
st_session *st_restore_stream(const st_session *, uint64_t length, st_source, void *context);
int st_save(st_session *, char *buffer, uint32_t capacity, uint32_t *length);
st_session *st_restore(const st_session *, const char *bytes, uint32_t length);
int st_options(st_game *, uint32_t seed);
/* Configure before opening. The frozen plan and its reasons are shared by all forks. */
int st_history(st_game *, const char *option, const char *name, const char *value);
typedef struct st_retention {
    const char *name, *lifetime, *reason;
    int32_t transient, reachable;
} st_retention;
uint32_t st_retention_count(const st_session *);
int st_retention_at(const st_session *, uint32_t index, st_retention *out);
uint64_t st_shared_rows(const st_session *);
/* Counts exclude the empty collection. Field indexing can be inspected without reading game data. */
typedef struct st_storage_info {
    uint64_t handles, expired, pending, distinct, writes, deltas, changes;
} st_storage_info;
int st_storage(const st_session *, st_storage_info *out);
int st_field_retention(const st_session *, const char *name, int32_t *deltas, int32_t *changes);
int st_expose(st_game *, const char *field, const char *scope);
/* Read a declared result shape for a trusted projection. No access to values is granted. */
enum { ST_VALUE=1, ST_ENTITY_REF, ST_EVENT_REF, ST_REF_LIST, ST_EVENT_LIST };
int st_projection_kind(const st_session *, const char *name, int32_t query);
int st_project(const st_session *, int32_t viewer, int32_t entity, const char *field, int32_t *out);
// Fill visible and value in place. An inaccessible or absent field produces {0,0}.
typedef struct {
    int32_t entity;
    const char *field;
    int32_t visible, value;
} st_field_read;
int st_project_many(const st_session *, int32_t viewer, st_field_read *fields, uint32_t count);
// For trusted progress checks only. Zero denotes no open request.
int st_pending_actor(const st_session *, int32_t *actor);
int st_pending(const st_session *, int32_t viewer, st_offer *);
enum { ST_NO_REQUEST=1, ST_MUST, ST_MAY };
int st_pending_requirement(const st_session *, int32_t viewer);
// Distinguish scalar, entity and event offers without exposing other viewers' prompts.
int st_pending_kind(const st_session *, int32_t viewer);
int st_list_item(const st_session *, int32_t list, uint32_t index, int32_t *out);
int st_answer(st_session *, uint64_t expected, int32_t actor, uint64_t request, int32_t choice, int32_t *out);
int st_decline(st_session *, uint64_t expected, int32_t actor, uint64_t request, int32_t *out);
st_session *st_replay(const st_session *, uint64_t omit);
int st_query(const st_session *, int32_t actor, const char *name, const int32_t *args, uint32_t n, int32_t *out);

// Copy list query results from an isolated draft. Pass NULL to measure the required element count.
int st_query_items(const st_session *, int32_t actor, const char *name, const int32_t *args, uint32_t n,
                   int32_t *items, uint32_t capacity, uint32_t *length);

// Opaque event handles use the same argument slots as other values. Zero is the opening boundary.
// Translate only on the owning branch. Reconstructed suffixes invalidate earlier handles.
typedef int32_t st_event;
// Only the chooser may read the work linked explicitly to a target offer. Zero if absent.
int st_pending_work(const st_session *, int32_t viewer, st_event *out);
int st_event_at(const st_session *, uint64_t position, st_event *out);
int st_event_position(const st_session *, st_event event, uint64_t *position);
// Inspect one active queue item by exact opening event. Pass NULL for args to measure.
typedef struct {
    const char *name;
    int32_t controller, link;
    uint32_t depth, argc;
} st_work_info;
int st_work(const st_session *, st_event work, st_work_info *out, int32_t *args, uint32_t capacity);
// Follow the original work handle through suspension and terminal disposition.
typedef struct {
    const char *status;
    st_event transition, decision, completion, request;
} st_work_progress;
int st_work_state(const st_session *, st_event work, st_work_progress *out);
// Read one unavailable or veto occurrence within this resolution, newest first.
// Ordinals start at 1. An absent occurrence returns the opening event.
int st_work_issue(const st_session *, st_event work, uint32_t ordinal, st_event *out);
// Historical authority includes the change at through. Zero selects the latest
// state. Returned identities may have retired. The handoff is zero if unchanged.
typedef struct {
    int32_t initial, controller;
    st_event handoff;
    uint32_t count;
} st_work_control_info;
int st_work_control(const st_session *, st_event work, st_event through, st_work_control_info *out);
// Trusted exact lookups. A scalar field selects live identities in ascending order.
// A membership field selects owners of a member. The optional second field is scalar.
// Pass NULL for items to measure. These functions never append journal entries.
int st_entities(const st_session *, int32_t *items, uint32_t capacity, uint32_t *count);
int st_find(const st_session *, const char *field, int32_t value, const char *other, int32_t match,
            int32_t *items, uint32_t capacity, uint32_t *count);
int st_events_by(const st_session *, const char *name, const char *argument, int32_t value,
                 st_event since, st_event through, st_event *items, uint32_t capacity, uint32_t *count);
// Indexed named facts and finishes in (since, through]. Pass a null output buffer to measure.
int st_events(const st_session *, const char *name, st_event since, st_event through,
              st_event *items, uint32_t capacity, uint32_t *count);
// Retained facts or helper finishes owned by this action. A distinct key keeps the first per value.
int st_outcomes(const st_session *, st_event completion, const char *fact, const char *distinct,
                st_event *items, uint32_t capacity, uint32_t *count);
// Newest matching facts and finishes through an inclusive event, in chronological order.
// Each name contributes once. Writes min(capacity, *total) events and reports the full match count.
int st_recent(const st_session *, const char *const *names, uint32_t name_count, st_event through,
              st_event *items, uint32_t capacity, uint32_t *total);
// Scope IDs are opening events. Zero means absent or still unfinished. Member ordinals start at one.
typedef struct {
    st_event chain, action, chain_finish, action_finish, publication;
    uint32_t ordinal, count;
} st_context;
// Read the three independent boundaries in one execution-parent traversal.
int st_event_lineage(const st_session *, st_event, st_context *, st_event *packet, st_event *work);
// Nearest packet opening, or zero outside retained work.
int st_event_packet(const st_session *, st_event event, st_event *out);
// Nearest enclosing resolution's queue identity, or zero outside resolution.
int st_event_work(const st_session *, st_event event, st_event *out);
// Trusted host lookup. The active request's enclosing resolution, or zero.
// Independent of a pending item the request may be choosing targets for.
int st_resolving_work(const st_session *, st_event *out);
int st_event_context(const st_session *, st_event event, st_context *out);
int st_group_member(const st_session *, st_event publication, uint32_t ordinal, st_event *out);

// Journal positions start at 1. Position 0 is the opening state. Argument indices start at 0.
uint64_t st_size(const st_session *);
int st_read(const st_session *, uint64_t position, st_row *out);
int st_argument(const st_session *, uint64_t position, uint32_t index, int32_t *out);
int st_at(const st_session *, uint64_t position, int32_t entity, const char *field, int32_t *out);

#ifdef __cplusplus
}
#endif
#endif
