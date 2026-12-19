// Own the inert game vocabulary shared by catalog admission and execution.
#pragma once
#include "strata.h"
#include <map>
#include <memory>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>

namespace strata {
using Number = int32_t;
using Name = std::string;
using Address = std::pair<Number, Name>;
using Values = std::map<Address, Number>;
using Args = std::vector<Number>;

inline void check(bool ok, const char *message) {
    if (!ok) throw std::invalid_argument(message);
}
inline void check(bool ok, const Name &message) {
    if (!ok) throw std::invalid_argument(message);
}

enum class Type { integer, boolean, reference, list, identity, none, event, event_list, optional_reference };

inline bool collection_type(Type type) {
    return type == Type::list || type == Type::event_list;
}
struct Membership { Name exclusive; Number capacity; bool self = false; };
struct Field { Type type; Number initial; };
struct Parameter { Name name; Type type; };
struct Signature {
    Name kind, name, text, result;
    std::vector<Parameter> params;
    Type output;
    size_t slot(const Name &) const;
    size_t outcome_key(const Name &) const;
    void check_replacement(const Signature &) const;
};

enum class Op {
    literal, arg, original, actor, get, local, last, seen, historical,
    plus, minus, minimum, maximum, equal, less, both, either, negate,
    guard, branch, store, write, amend, invoke, emit, drop, finish,
    create, retire, live, entities, empty, append, erase, contains, count, nth, prefix, shuffle,
    each, filter, next, collect, sample, multiply, divide, absolute,
    choose, prompt, transfer, chooser, batch, flush, queue, resolve, cancel, copy, retarget,
    queued, owner, handoff, history, event_arg, at_position, event_count, controller, attempt, deny, rewrite, pending, matching, remember, recover,
    ancestor, event_result, again, retract, link, linked, withdraw,
    events, next_event, cursor, caused_by, publisher, anchor, unique, opening, earlier, latest, publish, test, lookup,
    publication, collect_fact, release, group_of, group_size, group_member, action_of, chain_of, work_at, has_work, offer, waiting, owners, assigned, has_member, routed, dispatch, enqueue_by, available, require_pool, report_choice,
    times, next_time, finish_abilities, stabilize, recheck, exclusive, protected_choice, history_by, is_event, distinct_options, within_limits, lookup_pair, changed, merge_unique, mandatory, results, disposition, work_is, work_end, work_transition, queue_revision, queued_since, count_by, work_of, between, copy_resolved, copied_from, copy_pending, copy_cancelled, work_items, offer_event, unique_by, work_controller, work_handoff, queue_removal, offer_for, offer_event_for, request_event, request_work, linked_work, linked_source, select_by, align, map_refs, has_value, merge_ids, veto, selection_options, can_reserve, work_position, removed_work,
    atomic, outcomes, optional_items, flat_refs, events_by, history_through, existed, any, and_then, gather_refs,
    collect_events, index_events, index_next, group_heads, group_key, group_members, ranked_work, measure, admitted,
    created_since, retired_since, packet, packet_end, packet_of, packet_anchor, enqueue, permits
};
struct Instruction {
    Instruction(Op operation, const Name &label, Number argument = 0, size_t index = 0, const Name &key = {})
        : op(operation), name(label), value(argument), slot(index), member(key) {}
    Op op;
    bool exclusive = false;
    bool mandatory = false;
    bool atomic = false;
    bool conditional = false; // Inside a lexical block that a query can skip.
    bool fixed_route = false; // The key was a literal operand at admission.
    Name name;
    Number value = 0;
    Number route_key = 0;
    size_t slot = 0;
    Name member = {};

    bool asks() const {
        return op == Op::prompt || op == Op::choose || op == Op::offer || op == Op::offer_for ||
               op == Op::offer_event || op == Op::offer_event_for;
    }
    bool links_work() const { return op == Op::offer_for || op == Op::offer_event_for; }
    bool offers_events() const { return op == Op::offer_event || op == Op::offer_event_for; }
    const char *request_kind() const {
        if (offers_events()) return "event";
        return op == Op::offer || op == Op::offer_for ? "identity" : "";
    }
    // Only a dispatched or restored question has a decline policy.
    bool allows_decline() const { return slot != 0; }
};
using Program = std::vector<Instruction>;
struct Rule { Name name; Program code; };
enum class Recursion { allowed, forbidden, guarded };
struct Definition {
    Signature signature;
    Program body;
    std::vector<Rule> before, after;
    bool transient = false;
    bool inspect_field = false; // Derived on the frozen game. Never changes committed execution.
    bool exported = false;
    Recursion recursion = Recursion::allowed;
    Name scope = {};
};
struct Record;
struct CatalogRow {
    std::shared_ptr<const Record> data;
    uint64_t fingerprint;
    static CatalogRow freeze(const st_node *, uint32_t);
    const std::vector<st_node> &nodes() const;
};
// A takeback is confined to declared commands, observed facts and
// exact field addresses. A list may permit ordering alone.
struct TakebackScope {
    std::set<Name> commands, facts;
    std::map<Name,size_t> fields, orders;
    size_t subjects = 0;
};

struct Measure {
    Name event, method, key, amount, start, stop;
    size_t key_slot=0, value_slot=0;
};
struct HistoryPlan {
    Name mode="inspection";
    std::map<Name,Name> retain, limits, periods, openings;
    std::set<Name> roots, reachable;
    std::set<Name> addressed;
    std::set<Name> corrections;
    bool undo=false, published_only=false, explicit_collections=false;
    bool lifecycle_changes=false;
    bool rewrite_readers=false;
    std::set<Name> historical_fields, changed_fields;
    bool indexes(const Name &field) const { return !compact() || historical_fields.count(field); }
    std::map<Name,std::set<Name>> readers;
    std::map<Name,Name> reasons, summaries;
    std::vector<Name> order;
    std::vector<Measure> measures;
    std::map<Name,std::vector<size_t>> updates;
    bool compact() const { return mode!="inspection"; }
    bool keeps_inputs() const { return mode!="gameplay" || undo; }
};
struct Game {
    HistoryPlan history;
    void compile_history();
    void check_root(const Name &) const;
    uint64_t digest = 0;
    std::map<Name,std::map<Name,CatalogRow>> records;
    void publish_record(const Name &, const Name &, CatalogRow);
    std::map<Name, TakebackScope> takebacks;
    TakebackScope compile_takeback(const CatalogRow &) const;
    std::map<Name, Field> fields;
    std::map<Name, Membership> memberships;
    std::map<Name, Name> requirements;
    std::set<Number> entities;
    Values seeds;
    std::map<Name, Definition> definitions;
    std::map<Name, std::map<Number,Name>> routes;
    std::map<Name, std::map<Name,Number>> ranks;
    std::set<Name> rules, lookups, result_sources;
    bool observe_queue = false, observe_removals = false;
    std::map<Name, std::set<size_t>> history_keys;
    uint32_t seed = 1;
    std::map<Name, Name> visibility;
    const Definition &definition(const Name &) const;
    const Field &field(const Name &) const;
    void validate(Type, Number) const;
    void ready() const;
};

uint64_t fingerprint(Game &);
Type type(const Name &);
Name identifier(const Name &);
Signature declare(Name kind, Name name, Name signature, Name output);
void check_ability_instruction(const Game &, const Name &, const Name &);
Program compile(const Game &, const Signature &, const Name &phase, const Name &owner, const st_code *, uint32_t);
}
