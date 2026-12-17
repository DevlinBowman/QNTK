// Allocate persistent identities, enforce live references and preserve historical membership after retirement.
#include "runtime/world.hpp"
#include <limits>
#include <algorithm>

namespace strata {
World::World(std::shared_ptr<const Game> catalog) : game(std::move(catalog)) {
    lists.emplace_back();
    lists.settle({});
    measures.edit().resize(game->history.measures.size());
    for (const auto &name : game->result_sources) results.try_emplace(name);
    for (const auto &[name, slots] : game->history_keys)
        for (const auto slot : slots) keyed[name].try_emplace(slot);
    state = game->seeds;
    live = game->entities;
    allocated = *live.rbegin(); // Game::ready requires an initial actor.
    random = game->seed;
    reindex();
}

void World::validate(Type t, Number n) const {
    // Only optional references admit absence. Present values obey normal liveness.
    if (t == Type::optional_reference && n != 0) t = Type::reference;
    if (t == Type::event) position(n);
    else if (t == Type::reference) {
        if (!live.count(n)) throw std::invalid_argument("unknown entity " + std::to_string(n));
    }
    else if (t == Type::identity)
        check(game->entities.count(n) || (n > *game->entities.rbegin() && n <= allocated), "unknown identity");
    else if (t == Type::list) {
        const auto &values = items(n);
        check(values.empty() || values.front() > 0, "expected entity list");
    }
    else game->validate(t, n);
}

void World::validate_arguments(const Signature &signature, const Args &args) const {
    if (args.size() != signature.params.size())
        throw std::invalid_argument("incorrect argument count for " + signature.name);
    for (size_t i=0; i<args.size(); ++i) validate(signature.params[i].type,args[i]);
}

void Runtime::lifecycle(Frame &f, const Instruction &i) {
    if (i.op == Op::create) {
        check(world.allocated < INT32_MAX, "identity limit");
        Number id = ++world.allocated;
        edits.create(world,id);
        world.append({world.revision, f.parent, actor, "create", i.name, {}, id});
        f.stack.push_back(id);
        return;
    }
    auto id = take(f.stack);
    world.validate(Type::reference, id);
    for (const auto &pause : world.suspended.read()) {
        check(id != pause.request.chooser, "cannot retire pending chooser");
        if (choice_type(world.entry(pause.request.id)) != Type::reference) continue;
        const auto &choices = world.items(pause.request.choices);
        check(std::find(choices.begin(),choices.end(),id) == choices.end(), "cannot retire offered choice");
    }
    for (const auto &item : world.queue.read()) {
        check(id != item.link, "entity has linked work");
        check(id != item.owner, "entity controls pending work");
        const auto &params = world.game->definition(item.name).signature.params;
        for (size_t k = 0; k < params.size(); ++k) {
            const auto type = params[k].type;
            if (type == Type::reference || type == Type::optional_reference)
                check(item.args[k] != id, "pending work requires live reference");
        }
    }
    world.check_detached(id);
    edits.retire(world,id);
    world.append({world.revision, f.parent, actor, "remove", i.name, {}, id});
}

void Runtime::flush(Position parent) try {
    check(batching, "no batch to flush");
    batching = false;
    // Release outgoing claims first so transfers and swaps are independent of address order.
    if (!world.game->memberships.empty())
        for (const auto &[key, value] : batch)
            edits.detach(world,key.first,key.second,world.read(key.first,key.second),value);
    const auto start = record(parent, "batch", "apply");
    for (const auto &[key, value] : batch) {
        apply_write(start,key.first,key.second,world.read(key.first,key.second),value);
        world.journal.back().reference = start;
    }
    edits.validate_locations(world);
    batch.clear();
} catch (const std::exception &error) {
    diagnostics.fault(error.what());
    diagnostics.last()->batch = 1;
    throw;
}
}
