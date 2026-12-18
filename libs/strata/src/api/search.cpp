// Trusted clients use the same ordered field and argument indexes as rules.
// Only the first request for an undeclared index builds it from retained data.
#include "api/boundary.hpp"
#include <algorithm>

using namespace strata;
namespace {
template<class Matches>
void output(const Matches &matches, Number *items, uint32_t capacity, uint32_t *count) {
    required(count) = uint32_t(matches.size());
    if (!items) return;
    check(capacity >= matches.size(), "lookup buffer too small");
    std::copy(matches.begin(), matches.end(), items);
}

void index_field(World &world, const Name &field, Number value) {
    const auto type = world.game->field(field).type;
    check(!collection_type(type), "expected scalar field");
    world.validate(type, value);
    if (world.indexes.count(field)) return;
    FieldIndex built;
    for (auto id : world.live) built.emplace(world.read(id,field),id);
    world.indexes.emplace(field,std::move(built));
}

Args find(World &world, const Name &field, Number value, const char *other, Number match) {
    if (world.game->memberships.count(field)) {
        check(!other, "membership lookup takes one field");
        world.validate(Type::identity,value);
        return world.member_owners(field,value);
    }
    index_field(world,field,value);
    if (!other) return world.matching(field,value);
    index_field(world,other,match);
    return world.matching(field,value,other,match);
}

size_t index_argument(World &world, const Name &name, const Name &argument, Number value) {
    const auto &source=world.game->definition(name);
    check(!source.transient,"history unavailable for "+name);
    const auto &signature = source.signature;
    const auto slot = signature.slot(argument);
    const auto type = signature.params.at(slot).type;
    check(!collection_type(type), "history key must be scalar");
    // References valid at publication may have retired by inspection.
    if (type == Type::reference || (type == Type::optional_reference && value))
        world.validate(Type::identity,value);
    else world.validate(type,value);
    auto &columns = world.keyed[name];
    if (columns.count(slot)) return slot;
    World::HistoryBuckets built;
    auto rows = world.occurrences.find(name);
    if (rows != world.occurrences.end())
        for (auto pos : rows->second) built[world.entry(pos).args.at(slot)].push_back(pos);
    columns.emplace(slot,std::move(built));
    return slot;
}
}

int st_outcomes(const st_session *s, st_event completion, const char *fact, const char *distinct,
                st_event *items, uint32_t capacity, uint32_t *count) {
    return status([&] {
        const auto &world = required(s).value;
        const auto name = text(fact);
        const auto &source = world.game->definition(name);
        const auto key = source.signature.outcome_key(distinct ? text(distinct) : "");
        check(!source.transient,"history unavailable for "+name);
        output(world.outcomes(name,world.position(completion),key),items,capacity,count);
    });
}

int st_entities(const st_session *s, Number *items, uint32_t capacity, uint32_t *count) {
    return status([&] { output(required(s).value.live,items,capacity,count); });
}

int st_find(const st_session *s, const char *field, Number value, const char *other, Number match,
            Number *items, uint32_t capacity, uint32_t *count) {
    return status([&] {
        output(find(required(s).value,text(field),value,other,match),items,capacity,count);
    });
}

int st_events_by(const st_session *s, const char *name, const char *argument, Number value,
                 st_event since, st_event through, st_event *items, uint32_t capacity, uint32_t *count) {
    return status([&] {
        auto &world = required(s).value;
        const auto key = text(name);
        const auto slot = index_argument(world,key,text(argument),value);
        output(world.window_by(key,slot,value,world.position(since),world.position(through)),items,capacity,count);
    });
}
