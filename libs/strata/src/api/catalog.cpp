// Register external game definitions through the same C boundary for every language binding.
#include "api/admission.hpp"

namespace strata { thread_local char failure[1024]; }
using namespace strata;

const char *st_error() { return failure; }
st_game *st_create() { return protect([] { return new st_game{}; }); }
void st_destroy(st_game *g) { delete g; }

int st_field(st_game *g, const char *key, const char *kind, Number initial) {
    return catalog_status(key,[&] {
        auto t = type(text(kind));
        check(t != Type::none, "void field");
        auto &fields = required(g).value.fields;
        check(fields.emplace(identifier(text(key)), Field{t, initial}).second, "duplicate field");
    });
}

int st_membership(st_game *g, const char *field, const char *exclusive, Number capacity) {
    return catalog_status(field,[&] {
        auto &game = required(g).value;
        Name name = text(field), group = text(exclusive);
        check(game.field(name).type == Type::list, "membership requires a list");
        check(capacity >= 0 && capacity <= 65536, "invalid membership capacity");
        if (!group.empty()) identifier(group);
        check(game.memberships.emplace(name,Membership{group,capacity}).second, "duplicate membership field");
    });
}

static int location(st_game *g, const char *field, const char *group, bool claim) {
    return catalog_status(field,[&] {
        auto &game = required(g).value;
        auto name = text(field), key = identifier(text(group));
        const auto &flag = game.field(name);
        check(flag.type == Type::boolean && !flag.initial, "expected false-default boolean");
        check(!game.memberships.count(name) && !game.requirements.count(name), "duplicate location field");
        if (claim) game.memberships.emplace(name,Membership{key,1,true});
        else game.requirements.emplace(name,key);
    });
}
int st_claim(st_game *g, const char *field, const char *group) { return location(g,field,group,true); }
int st_require_membership(st_game *g, const char *flag, const char *group) { return location(g,flag,group,false); }

int st_entity(st_game *g, Number id) {
    return catalog_status(nullptr,[&] {
        check(id > 0 && required(g).value.entities.insert(id).second, "invalid or duplicate entity");
    });
}

int st_seed(st_game *g, Number id, const char *key, Number value) {
    return catalog_status(key,[&] {
        auto &game = required(g).value;
        game.validate(Type::reference, id);
        game.validate(game.field(text(key)).type, value);
        game.seeds[{id, key}] = value;
    });
}

int st_declare(st_game *g, const char *kind, const char *name, const char *signature, const char *result) {
    return catalog_status(name,[&] {
        Definition def{declare(text(kind), text(name), text(signature), text(result)), {}, {}, {}};
        if (def.signature.kind == "ability") def.scope = "chain";
        if (def.signature.kind == "interrupt") def.scope = "interrupt";
        check(required(g).value.definitions.emplace(name, std::move(def)).second, "duplicate definition");
    });
}

int st_nonrecursive(st_game *g, const char *name) {
    return catalog_status(name,[&] {
        auto &game=required(g).value;
        const auto &s=game.definition(text(name)).signature;
        check(s.kind=="query" || s.kind=="procedure","expected a query or procedure");
        auto &d=game.definitions.at(s.name);
        check(d.recursion==Recursion::allowed && d.body.empty(),"declare nonrecursive once before the body");
        d.recursion=Recursion::forbidden;
    });
}

int st_scope(st_game *g, const char *name, const char *role) {
    return catalog_status(name,[&] {
        auto &defs = required(g).value.definitions;
        auto it = defs.find(text(name));
        check(it != defs.end(), "unknown scope definition");
        auto &d = it->second;
        check(d.signature.kind == "procedure" || d.signature.kind == "command", "invalid scope target");
        const auto label = text(role);
        check(label == "chain" || label == "action", "invalid scope role");
        check(d.scope.empty(), "duplicate scope");
        d.scope = label;
    });
}

int st_export(st_game *g, const char *name) {
    return catalog_status(name,[&] {
        auto &game = required(g).value;
        const auto &s = game.definition(text(name)).signature;
        check(s.kind == "procedure" || s.kind == "query", "export a procedure or query");
        game.definitions.at(s.name).exported = true;
    });
}

int st_is_exported(const st_game *g, const char *name, int32_t *out) {
    return status([&] { required(out) = required(g).value.definition(text(name)).exported; });
}

static void attach(Game &game, Name phase, Name name, Name target, const st_code *code, uint32_t n) {
    check(phase == "body" || phase == "before" || phase == "after", "unknown phase");
    identifier(name);
    auto it = game.definitions.find(target);
    if (it == game.definitions.end())
        throw CatalogError("compile.unknown_definition",target,"unknown target " + target);
    auto &d = it->second;
    check(phase == "body" || d.signature.kind != "ability", "abilities only accept bodies");
    check(phase == "after" || d.signature.kind != "fact", "facts allow only after rules");
    check(d.signature.kind != "query" || phase != "after", "queries cannot have after rules");
    if (phase == "body") check(name == target && d.body.empty(), "invalid or duplicate body");
    else check(!game.rules.count(name), "duplicate rule");
    auto program = compile(game, d.signature, phase, name, code, n);
    for (const auto &instruction : program) {
        if (instruction.op == Op::lookup || instruction.op == Op::lookup_pair || instruction.op == Op::has_value)
            game.lookups.insert(instruction.name);
        if (instruction.op == Op::lookup_pair) game.lookups.insert(instruction.member);
        if (instruction.op == Op::queue_revision) game.observe_queue = true;
        if (instruction.op == Op::queue_removal) game.observe_removals = true;
        if (instruction.op == Op::results) game.result_sources.insert(instruction.name);
        if (instruction.op == Op::history_by || instruction.op == Op::count_by || instruction.op == Op::events_by)
            game.history_keys[instruction.name].insert(instruction.slot);
    }
    if (phase == "body") {
        d.body = std::move(program);
    } else {
        game.rules.insert(name);
        auto &rules = phase == "before" ? d.before : d.after;
        rules.push_back({name, std::move(program)});
    }
}

int st_program(st_game *g, const char *phase, const char *name, const char *on,
               const st_code *code, uint32_t count) {
    return catalog_status(name,[&] { attach(required(g).value, text(phase), text(name), text(on), code, count); });
}

uint32_t st_count(const st_game *g) {
    return g ? static_cast<uint32_t>(g->value.definitions.size()) : 0;
}

int st_describe(const st_game *g, uint32_t index, const char **kind, const char **name,
                const char **signature, const char **result) {
    return status([&] {
        const auto &items = required(g).value.definitions;
        check(index < items.size(), "unknown definition index");
        const auto &s = std::next(items.begin(), index)->second.signature;
        required(kind) = s.kind.c_str();
        required(name) = s.name.c_str();
        required(signature) = s.text.c_str();
        required(result) = s.result.c_str();
    });
}
