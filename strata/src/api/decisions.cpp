// Evaluate candidate inputs through ordinary query or transaction execution. Expose rule refusals
// separately from malformed input and preserve legacy submit and answer failure semantics.
#include "api/boundary.hpp"
using namespace strata;

namespace {
Input command(const World &world, Number actor, const char *key, const Number *values, uint32_t n) {
    auto name = text(key);
    auto definition = world.game->definitions.find(name);
    if (definition == world.game->definitions.end()) {
        diagnostics.add("input","input.unknown","admission","unknown definition");
        throw std::invalid_argument("unknown definition " + name);
    }
    const auto &params = definition->second.signature.params;
    if (n != params.size() || (n && !values)) invalid_input("input.arguments","invalid arguments");
    return {actor,name,n ? Args(values,values+n) : Args{}};
}

Input response(Number actor, Position id, const Number *choice) {
    if (!id) invalid_input("input.request","invalid request");
    return {actor,{},choice ? Args{*choice} : Args{},id};
}

Number play(World &world, Position expected, const Input &input, st_verdict &out) {
    try {
        auto value = submit(world,expected,input,{&out,false});
        if (out.status != ST_BLOCKED) diagnostics.commit();
        return value;
    } catch (const Rejection &failure) {
        out = failure.signal;
        return 0;
    }
}

st_verdict probe(World &world, Number actor, const st_candidate &candidate) {
    try {
        auto input = command(world,actor,candidate.name,candidate.values,candidate.count);
        if (candidate.query == 1) return inspect_query(world,actor,input);
        st_verdict result{};
        submit(world,world.revision,input,{&result,true});
        return result;
    } catch (const Rejection &failure) {
        return failure.signal;
    } catch (const std::invalid_argument &error) {
        diagnostics.fault(error.what());
        return {};
    }
}
}

int st_probe(st_session *s, Position expected, Number actor, const st_candidate *items, uint32_t n,
             st_verdict *out) {
    return st_probe_detailed(s,expected,actor,items,n,out,nullptr);
}

int st_probe_detailed(st_session *s, Position expected, Number actor, const st_candidate *items,
                      uint32_t n, st_verdict *out, st_diagnostic *reports) {
    return status([&] {
        auto &world = required(s).value;
        check(expected == world.revision, "stale revision");
        world.validate(Type::reference,actor);
        check(!n || (items && out), "missing candidate buffer");
        s->lookups.at(expected);
        for (uint32_t i = 0; i < n; ++i) {
            const auto &item = items[i];
            diagnostics.begin(expected,actor,item.name,0,true);
            if (reports) reports[i] = {};
            if (item.query != 0 && item.query != 1) {
                out[i] = {};
                if (reports) reports[i] = diagnostics.add("input","input.kind","admission","invalid candidate");
                continue;
            }
            const auto kind = item.query ? RequestKind::predicate : RequestKind::command;
            auto result = s->lookups.get(actor,kind,item,[&] {
                Answer value{probe(world,actor,item)};
                if (!diagnostics.count && value.decision.status == ST_BLOCKED) refusal(value.decision);
                if (auto d = diagnostics.last()) value.diagnostic = std::make_shared<st_diagnostic>(*d);
                return value;
            });
            out[i] = result.decision;
            if (reports && result.diagnostic) reports[i] = *result.diagnostic;
        }
        diagnostics.reset();
    });
}

int st_lookup_stats(st_session *s, st_lookup_counts *out) {
    return status([&] {
        auto &session = required(s);
        required(out) = session.lookups.at(session.value.revision);
    });
}

int st_clear_lookups(st_session *s) {
    return status([&] {
        auto &session = required(s);
        session.lookups.reset(session.value.revision);
    });
}

int st_submit(st_session *s, Position expected, Number actor, const char *key,
              const Number *values, uint32_t n, Number *result) {
    return status([&] {
        diagnostics.begin(required(s).value.revision,actor,key);
        auto &world = required(s).value;
        auto &out = required(result);
        out = submit(world,expected,command(world,actor,key,values,n));
        diagnostics.commit();
    });
}

int st_try_submit(st_session *s, Position expected, Number actor, const char *key,
                  const Number *values, uint32_t n, Number *result, st_verdict *out) {
    return status([&] {
        diagnostics.begin(required(s).value.revision,actor,key);
        auto &world = required(s).value;
        auto &value = required(result);
        value = play(world,expected,command(world,actor,key,values,n),required(out));
    });
}

static int respond(st_session *s, Position expected, Number actor, Position id, const Number *choice,
                   Number *result, st_verdict *out, bool report) {
    return status([&] {
        auto &world = required(s).value;
        diagnostics.begin(world.revision,actor,choice ? "answer" : "decline",id);
        auto &value = required(result);
        auto input = response(actor,id,choice);
        if (report) value = play(world,expected,input,required(out));
        else {
            value = submit(world,expected,input);
            diagnostics.commit();
        }
    });
}

int st_answer(st_session *s, Position expected, Number actor, Position id, Number choice, Number *out) {
    return respond(s,expected,actor,id,&choice,out,nullptr,false);
}

int st_decline(st_session *s, Position expected, Number actor, Position id, Number *out) {
    return respond(s,expected,actor,id,nullptr,out,nullptr,false);
}

int st_try_answer(st_session *s, Position expected, Number actor, Position id, Number choice,
                  Number *result, st_verdict *out) {
    return respond(s,expected,actor,id,&choice,result,out,true);
}

int st_try_decline(st_session *s, Position expected, Number actor, Position id, Number *result, st_verdict *out) {
    return respond(s,expected,actor,id,nullptr,result,out,true);
}

int st_diagnostic_at(uint32_t offset, st_diagnostic *out) {
    if (!out || offset >= 8 || offset >= diagnostics.count) return 0;
    *out = diagnostics.entries[(diagnostics.count-1-offset)%8];
    return 1;
}
