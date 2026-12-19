// Keep resumable execution, authoritative live state and journal evidence in one branch-local world.
#pragma once
#include "runtime/storage/edits.hpp"
#include "runtime/diagnostic.hpp"
#include "runtime/storage/snapshot.hpp"
#include "runtime/storage/archive.hpp"
#include "runtime/storage/history/journal.hpp"
#include "runtime/collections/store.hpp"
#include <deque>
#include <memory>
#include <unordered_map>
#include <unordered_set>

namespace strata {
struct Loop {
    Number list, index, slot;
    Args output;
    // Distinct flattening is pure and cannot suspend, so its scratch set
    // is never part of a resumable checkpoint.
    std::unordered_set<Number> seen = {};
};
struct Frame {
    const Definition *definition = nullptr; // Rebound on first dispatch after restore. Never serialized.
    Name name;
    Args original, args;
    Position anchor = 0, parent = 0;
    Number result = 0, controller = 0;
    size_t phase = 0, rule = 0, pc = 0;
    Args stack, locals;
    std::vector<Loop> loops;
    bool discard = false;
    // Caller-local use indices require an actual recorded opening.
    Number site(const Instruction &i) const {
        return phase==1 && !definition->transient ? i.value : 0;
    }
};
struct Request {
    Position id = 0;
    Number chooser = 0, low = 0, high = 0, choices = 0;
    Name name;
};
inline Type choice_type(const Entry &request) {
    if (request.member == "event") return Type::event;
    return request.member == "identity" ? Type::identity : Type::reference;
}

struct Execution {
    std::deque<Frame> frames;
    Request request;
    Number initiator = 0;
};
struct Input {
    Number actor;
    Name name;
    Args args;
    Position answer = 0;
};
struct Work {
    Name name;
    Args args;
    Number owner;
    Position origin;
    Number link = 0;
};
using Totals = std::map<Number,int64_t>;
struct Reduction {
    bool open=false;
    Totals current,previous;
};
struct State {
    Snapshot<Reduction> measures;
    Snapshot<Number> cursors;
    Number allocated = 0, watermark = 0;
    uint32_t random = 1;
    Snapshot<Execution> suspended;
    Snapshot<Work, std::deque<Work>> queue;
    Position revision = 0;
};
// Replace the journal and every index keyed by its physical coordinates together.
struct HistoryStore {
    Journal journal;
    std::unordered_map<Position, Position> completions;
    std::set<WorkLink> work_links;
    std::set<WorkOrder> work_order;
    struct Progress { Position transition = 0, decision = 0, completion = 0; };
    std::unordered_map<Position, Progress> progress;
    std::unordered_map<Position, std::vector<Position>> handoffs, work_issues;
    std::vector<Position> queue_edits, queue_removals;
    using Positions = std::vector<Position>;
    std::map<Name, Positions> occurrences, changes;
    std::map<Name, std::unordered_map<Position, Positions>> results;
    using HistoryBuckets = std::unordered_map<Number, Positions>;
    std::map<Name, std::map<size_t, HistoryBuckets>> keyed;
    struct {
        std::map<Number, Positions> by_subject;
        Positions chronological;
    } lifetimes;
    std::map<Name, HistoryBuckets> writes;
};
struct Lineage {
    st_context context;
    Position packet, work;
};

struct World : State, HistoryStore {
private:
    World(const World &,Position prefix);
public:
    std::shared_ptr<const Game> game;
    Collections lists;
    Archive<Input> inputs;
    // Counterfactual branches reserve removed serials at their point of divergence.
    std::map<Position, Number> reservations;
    Number event(Position) const;
    Position position(Number) const;
    enum { scopes=1, ownership=2, resolution=4 };
    Lineage lineage(Position, unsigned wanted=scopes|ownership|resolution) const;
    st_context context(Position pos) const { return lineage(pos,scopes).context; }
    Position packet_of(Position pos) const { return lineage(pos,ownership).packet; }
    Position resolving_work(Position pos) const { return lineage(pos,resolution).work; }
    Number group_member(Position, uint32_t) const;

    explicit World(std::shared_ptr<const Game> catalog);
    Values state;
    std::set<Number> live;
    std::map<Name, FieldIndex> indexes;
    std::set<MembershipKey> members;
    std::set<ClaimKey> claims;
    Args member_owners(const Name &, Number) const;
    Args matching(const Name &, Number) const;
    Args matching(const Name &, Number, const Name &, Number) const;
    void check_detached(Number) const;
    void reindex();
    void reindex_work();
    bool has_value(const Name &, Number) const;
    void validate(Type, Number) const;
    void validate_arguments(const Signature &, const Args &) const;
    const Rule *current_rule(const Frame &) const;
    const Instruction &current_instruction(const Frame &) const;
    bool in_scope(const Execution &, bool Instruction::*) const;
    bool protected_choice() const;
    void index_work(const Entry &, Position);
    void unindex_work(const Entry &) noexcept;
    Position caller(Position) const;
    Position work_origin(Number) const;
    Number work_position(Number) const;
    st_work_progress work_state(Number) const;
    st_work_control_info work_control(Number, Number) const;
    Number queued_since(Number) const;
    size_t locate_work(Number) const;
    Number read(Number, const Name &) const;
    bool indexes_field(const Name &) const;
    Number at(Position, Number, const Name &);
    bool exists(Position, Number) const;
    const Entry &entry(Position) const;
    Number changed(const Name &, Position);
    Number lifecycle_since(Op, Position);
    Number history_by(const Instruction &, Number, Number) const;
    void index(Position);
    void truncate(size_t) noexcept;
    Position last(const Name &) const;
    Args window(const Name &, Position, Position, bool direct = false) const;
    Args window_by(const Name &, size_t slot, Number value, Position since, Position through) const;
    Args outcomes(const Name &, Position, size_t) const;
    Position append(Draft);
    void observe(const Name &,const Args &);
    Number measure(size_t,Number) const;
    void reserve_event();
    Position collection_prefix() const;
    void validate_collections() const;
    void retain_input(const Input &, Position prefix);
    void commit_input(const Input &, Position prefix);
    Number cursor(Position,Number);
    Number list(Args);
    const Args &items(Number) const;
    bool offered(const Request &,Number) const;
};

struct Retraction {
    Position revision;
    const TakebackScope *scope = nullptr;
    Args subjects = {};
};
bool confined(const World &,Position first,const Retraction &,Number actor,Position request=0);

bool preserves_survivors(const World &,const World &,Position,const Retraction &);
struct Report { st_verdict *out = nullptr; bool preview = false; };
Number apply_input(World &, Position expected, const Input &, Report report = {});
Number submit(World &, Position, const Input &, Report report = {});
World replay(const World &, Position omit = 0);
struct Rejection : std::invalid_argument {
    st_verdict signal;
    explicit Rejection(st_verdict v) : std::invalid_argument(v.reason), signal(v) {}
};
struct Runtime {
    World &world;
    Number actor;
    const size_t initial_rows = world.journal.size();
    Execution execution{};
    static constexpr uint32_t steps = 65536;
    uint32_t budget = steps;
    // All top-level procedure probes share a finite allowance. Nested
    // probes spend their parent's fuel, never a fresh allowance.
    uint32_t probe_steps = 64 * steps;
    bool probing = false;
    bool inspecting = false; // Set only by the read-only API inside QueryScope.
    Edits edits{};
    std::vector<Draft> staged{};
    Values batch{};
    bool batching = false;
    st_verdict feedback{}, blocked{}, vetoed{};
    Number veto_source = 0;
    bool unavailable = false, atomic_failure = false;
    bool settle_unavailable(size_t stop);
    bool waiting = false, denied = false;
    st_verdict rejection(const Frame &, const Instruction &) const;

    Position record(Position, Name kind, Name name, const Args &args = {}, Number result = 0);
    Number recall(Position, const Instruction &, Number);
    void apply_write(Position, Number, const Name &, Number, Number);
    void write(Position, Number, const Name &, Number);
    void amend(Frame &, const Instruction &, Number);
    void flush(Position);
    void enter(const Name &, Args, Position, bool discard = false, Number site = 0);
    Number run(size_t stop = 0);
    void attempt(Frame &, const Instruction &);
    void repeat(Frame &, const Instruction &);
    void refuse_takeback(Frame &, const Instruction &);
    void retract(Frame &, const Instruction &);
    void step(Frame &, const Instruction &, size_t boundary);
    void dispatch(Frame &, const Instruction &);
    void invoke(Frame &, const Instruction &);
    void release(Frame &);
    bool next_member(Frame &);
    void deliver(Frame &, Position);
    void advance(Frame &, size_t boundary);
    Number evidence(Frame &, const Instruction &);
    Number indexed(Frame &, const Instruction &);
    Number evaluate(Frame &, const Instruction &);
    bool within_limits(Frame &, const Instruction &);
    Number distinct_options(Frame &, const Instruction &);
    Number collection(Frame &, const Instruction &);
    Number project_group(Frame &, const Instruction &);
    Number index_groups(const Loop &, size_t);
    void events(Frame &, const Instruction &);
    Number inspect_context(Frame &, const Instruction &);
    Number lineage(Frame &, const Instruction &);
    void iterate(Frame &, const Instruction &);
    void choice_requirement(Frame &, const Instruction &);
    void respond(Execution &, const Args &, bool forced);
    void interact(Frame &, const Instruction &);
    void associations(Frame &, const Instruction &);
    void edit_work(Frame &, const Instruction &, Work &, Number);
    void enqueue(Frame &, const Instruction &);
    void copy_from(Frame &, const Instruction &);
    void copy_work(Frame &, Work, bool);
    Work remove_work(size_t);
    void settle_work(Frame &, const Instruction &, size_t);
    void disposition(Frame &, const Instruction &);
    void complete_work(Position begin, Position result, const char *status);
    void work(Frame &, const Instruction &);
    void ranked_work(Frame &, const Instruction &);
    Number sample(Number, Number, Position);
    void lifecycle(Frame &, const Instruction &);
};
inline Number take(Args &stack) {
    check(!stack.empty(), "missing runtime operand");
    auto value = stack.back();
    stack.pop_back();
    return value;
}
inline void store_local(Args &locals, size_t slot, Number n) {
    if (locals.size() <= slot) locals.resize(slot + 1);
    locals[slot] = n;
}
}
