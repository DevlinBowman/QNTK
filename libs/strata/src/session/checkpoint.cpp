// Bind checkpoints to exact setup and compiled instructions. Checksums detect accidental corruption in trusted saves.
#include "session/layout.hpp"
#include "session/history.hpp"
#include "api/boundary.hpp"
#include <cstring>

namespace strata {
static void encode_program(codec::Writer &io, Program &program) {
    size_t length = program.size();
    io.integer(length);
    for (auto &i : program) {
        int op = int(i.op);
        codec::record(io, op, i.name, i.member, i.value, i.slot);
        // Copies now record the inherited source. Old histories cannot
        // distinguish this operation from an independent copy of linked work.
        if (i.op==Op::copy) {
            Name version="copy.link.1";
            io.string(version);
        }
    }
}

static void encode_setup(codec::Writer &io, Game &game) {
    auto count = [&](size_t n) { io.integer(n); };
    io.integer(game.seed);
    codec::dictionary(io, game.visibility);
    codec::dictionary(io, game.seeds);
    Args ids(game.entities.begin(), game.entities.end());
    codec::sequence(io, ids);
    count(game.fields.size());
    for (auto &[name, f] : game.fields) {
        Name key = name;
        int type = int(f.type);
        codec::record(io, key, type, f.initial);
    }
    if (!game.memberships.empty()) {
        count(game.memberships.size());
        for (auto &[name, spec] : game.memberships) {
            Name key = name;
            codec::record(io, key, spec.exclusive, spec.capacity);
        }
    }
    if (!game.requirements.empty()) codec::dictionary(io, game.requirements);
    if (!game.ranks.empty()) {
        Name section = "work ranks";
        io.string(section);
        count(game.ranks.size());
        for (auto &[query,ranks] : game.ranks) {
            auto key = query;
            io.string(key);
            codec::dictionary(io,ranks);
        }
    }
    if (!game.routes.empty()) {
        count(game.routes.size());
        for (auto &[family,entries] : game.routes) {
            auto name = family;
            io.string(name);
            codec::dictionary(io,entries);
        }
    }
}

static void encode_history(codec::Writer &io,HistoryPlan &p) {
    if (!p.compact() && p.retain.empty() && p.roots.empty() && p.periods.empty()) return;
    Name version=p.published_only ? "history.published.1" : "history.1";
    // Older compact saves may have discarded inputs needed by a replacement.
    if (p.compact() && p.rewrite_readers) version+=".rewrite.1";
    codec::record(io,version,p.mode);
    codec::dictionary(io,p.periods);
    codec::dictionary(io,p.openings);
    codec::dictionary(io,p.retain);
    codec::dictionary(io,p.limits);
    std::vector<Name> roots(p.roots.begin(),p.roots.end());
    codec::sequence(io,roots);
}

uint64_t fingerprint(Game &game) {
    auto io=codec::Writer::hashing();
    encode_setup(io,game);
    encode_history(io,game.history);
    auto count = [&](size_t n) { io.integer(n); };
    for (auto &[key, def] : game.definitions) {
        auto &s = def.signature;
        codec::record(io, s.name, s.text, s.kind, s.result, def.exported);
        if (!def.scope.empty()) io.string(def.scope);
        // Only a live re-entry guard changes how an admitted program runs.
        if (def.recursion==Recursion::guarded) {
            Name version="nonrecursive.1";
            io.string(version);
        }
        encode_program(io, def.body);
        for (auto rules : {&def.before, &def.after}) {
            count(rules->size());
            for (auto &r : *rules) {
                io.string(r.name);
                encode_program(io, r.code);
            }
        }
    }
    for (auto &[collection,rows] : game.records) {
        auto name = collection;
        io.string(name);
        count(rows.size());
        for (auto &[key,row] : rows) {
            auto id = key;
            codec::record(io,id,row.fingerprint);
        }
    }
    return io.checksum();
}

// A suspended caller has dispatched its callee, and the innermost frame
// has dispatched its question. Both lookups use the preceding instruction.
static void validate_frames(const World &w, const Execution &s) {
    std::set<Name> protected_calls;
    for (const auto &f : s.frames) {
        const auto &d = w.game->definition(f.name);
        if (d.recursion!=Recursion::allowed)
            check(protected_calls.insert(f.name).second,"recursive continuation");
        check(f.args.size() == d.signature.params.size() && f.args.size() == f.original.size(), "bad frame");
        check(f.phase <= 2 && f.anchor && f.anchor <= f.parent && f.parent <= w.journal.size(), "bad continuation");
        if (f.phase == 1) check(f.pc && f.pc <= d.body.size(), "bad instruction");
        else {
            const auto &rules = f.phase == 0 ? d.before : d.after;
            check(f.rule < rules.size() && f.pc && f.pc <= rules[f.rule].code.size(), "bad rule");
        }
    }
}

static void validate_pause(const World &w, const Execution &s) {
    check(!s.frames.empty() && s.frames.size() <= 48, "invalid suspension");
    validate_frames(w,s);
    const auto &opening = w.entry(s.request.id);
    const auto &instruction = w.current_instruction(s.frames.back());
    check(opening.kind == "request" && instruction.asks() && instruction.name == s.request.name &&
          opening.name == s.request.name, "missing request");
    check(opening.actor==s.initiator, "inconsistent request initiator");
    check(opening.parent==s.frames.back().parent, "inconsistent request parent");
    check(opening.member == instruction.request_kind(), "inconsistent request kind");
    check(bool(opening.reference) == instruction.links_work(), "inconsistent request work");
    check(!w.in_scope(s, &Instruction::atomic), "cannot suspend inside atomic scope");
    const bool optional = instruction.allows_decline();
    check(optional ? opening.args.size()==5 && opening.args.back()==1 : opening.args.size()==4,
          "inconsistent request policy");
    check(opening.args[3]==s.request.choices && opening.args[1]==s.request.low &&
          opening.args[2]==s.request.high, "inconsistent request");
    if (instruction.op == Op::prompt) {
        check(!s.request.choices && (optional || s.request.low<=s.request.high), "impossible request");
    } else {
        check(s.request.choices && !w.items(s.request.choices).empty(), "impossible request");
    }
    w.validate(Type::reference, s.request.chooser);
    auto type = choice_type(opening);
    for (auto id : w.items(s.request.choices)) w.validate(type,id);
}

void rebuild(World &w) {
    w.reindex();
    check((w.game->history.keeps_inputs() ? w.revision : 0) == w.inputs.size(), "missing inputs");
    check(w.suspended.read().size() <= 48, "invalid request depth");
    for (const auto &pause : w.suspended.read()) validate_pause(w,pause);
    rebuild_history(w);
    w.validate_collections();
}

}
