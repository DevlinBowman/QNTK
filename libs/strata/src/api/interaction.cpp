// Trusted hosts bind viewers outside the VM. Only an offered answer at the expected revision can resume work.
#include "api/admission.hpp"
#include <algorithm>
using namespace strata;

int st_options(st_game *g, uint32_t seed) {
    return status([&] { required(g).value.seed = seed; });
}

int st_expose(st_game *g, const char *key, const char *scope) {
    return catalog_status(key,[&] {
        auto &game = required(g).value;
        auto name = text(key), access = text(scope);
        game.field(name);
        if (access != "*" && access != "self")
            check(game.field(access).type == Type::reference, "expected owner field");
        check(game.visibility.emplace(name, access).second, "duplicate exposure");
    });
}

static bool project(const World &world, Number viewer, Number id, const Name &field, Number &out) {
    const auto &policy = world.game->visibility;
    auto it = policy.find(field);
    if (it == policy.end() || !world.live.count(id)) return false;
    const Name &access = it->second;
    if (access != "*" && (access == "self" ? id : world.read(id,access)) != viewer) return false;
    out = world.read(id,field);
    return true;
}

int st_projection_kind(const st_session *s, const char *name, Number query) {
    return protect([&]() -> int {
        const auto &game = *required(s).value.game;
        auto key = text(name);
        auto kind = query ? game.definition(key).signature.output : game.field(key).type;
        if (kind == Type::reference || kind == Type::optional_reference || kind == Type::identity) return ST_ENTITY_REF;
        if (kind == Type::list) return ST_REF_LIST;
        if (kind == Type::event_list) return ST_EVENT_LIST;
        return kind == Type::event ? ST_EVENT_REF : ST_VALUE;
    });
}

int st_project(const st_session *s, Number viewer, Number id, const char *key, Number *out) {
    return status([&] {
        const auto &world = required(s).value;
        world.validate(Type::reference,viewer);
        check(project(world,viewer,id,text(key),required(out)), "unavailable field");
    });
}

int st_project_many(const st_session *s, Number viewer, st_field_read *fields, uint32_t count) {
    return status([&] {
        const auto &world = required(s).value;
        world.validate(Type::reference,viewer);
        check(!count || fields, "missing field buffer");
        for (uint32_t i = 0; i < count; ++i) {
            auto &row = fields[i];
            row.value = 0;
            row.visible = project(world,viewer,row.entity,text(row.field),row.value);
        }
    });
}

int st_pending_actor(const st_session *s, Number *actor) {
    return status([&] {
        const auto &pending = required(s).value.suspended.read();
        required(actor) = pending.empty() ? 0 : pending.back().request.chooser;
    });
}

// Only the top suspension belongs to the current chooser. A suspension
// always has an established request, including after checkpoint validation.
static const Execution *visible_request(const World &world, Number viewer) {
    const auto &stack = world.suspended.read();
    if (stack.empty() || stack.back().request.chooser != viewer) return nullptr;
    return &stack.back();
}

int st_pending(const st_session *s, Number viewer, st_offer *out) {
    return status([&] {
        const auto &world = required(s).value;
        required(out) = {};
        const auto *pause = visible_request(world,viewer);
        if (!pause) return;
        const auto &q = pause->request;
        *out = {q.id, world.revision, q.name.c_str(), q.low, q.high, q.choices};
    });
}

int st_pending_work(const st_session *s, Number viewer, st_event *out) {
    return status([&] {
        const auto &world = required(s).value;
        required(out) = 0;
        if (const auto *pause = visible_request(world,viewer))
            *out = world.event(world.entry(pause->request.id).reference);
    });
}

int st_pending_requirement(const st_session *s, Number viewer) {
    return protect([&]() -> int {
        const auto &world = required(s).value;
        const auto *pause = visible_request(world,viewer);
        if (!pause) return ST_NO_REQUEST;
        return world.current_instruction(pause->frames.back()).allows_decline() ? ST_MAY : ST_MUST;
    });
}

int st_pending_kind(const st_session *s, Number viewer) {
    return protect([&]() -> int {
        const auto &world = required(s).value;
        const auto *pause = visible_request(world,viewer);
        if (!pause || !pause->request.choices) return ST_VALUE;
        return choice_type(world.entry(pause->request.id)) == Type::event ? ST_EVENT_LIST : ST_REF_LIST;
    });
}

int st_list_item(const st_session *s, Number list, uint32_t index, Number *out) {
    return status([&] {
        const auto &items = required(s).value.items(list);
        required(out) = index ? items.at(index - 1) : Number(items.size());
    });
}
