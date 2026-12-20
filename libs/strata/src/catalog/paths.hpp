// Enumerate possible execution from the admitted instructions. All consumers
// follow the same relationships, with different roots and route precision.
#pragma once
#include "catalog/model.hpp"

namespace strata {
enum class PathScope { match, authoring };
enum class Link { direct, queued, replacement, addressed };

struct PathCoverage {
    std::set<Name> reachable;
    bool extended_by_rewrite=false;
};

uint32_t check_paths(const Game &, std::vector<st_path_issue> *);

std::set<Name> consequences(const Game &, const Definition &);
std::vector<st_consequence> consequence_edges(const Game &, const Definition &);
void check_recursion(Game &);
using QueryCycle = std::vector<const Name *>;
std::vector<QueryCycle> query_cycles(const Game &);

namespace paths {
template<class Follow, class Missing>
void dependencies(const Game &game, const Instruction &i, PathScope scope, Follow follow, Missing missing) {
    switch (i.op) {
    case Op::invoke: case Op::attempt: case Op::permits: case Op::emit:
        return follow(i.name,Link::direct);
    case Op::queue: case Op::enqueue:
        return follow(i.name,Link::queued);
    case Op::rewrite:
        return follow(i.member,Link::replacement);
    case Op::publish: case Op::collect_fact: case Op::again:
        return follow(i.name,Link::addressed);
    case Op::dispatch: case Op::enqueue_by: {
        const auto &family=game.routes.at(i.name);
        const auto kind=i.op==Op::enqueue_by ? Link::queued : Link::direct;
        if (scope==PathScope::authoring && i.fixed_route) {
            const auto target=family.find(i.route_key);
            if (target==family.end()) return missing(i.name,i.route_key);
            return follow(target->second,kind);
        }
        for (const auto &route:family) follow(route.second,kind);
        break;
    }
    default: break;
    }
}

// Both cycle checks and consequence discovery need calls within the current
// execution. A queued or rewritten operation belongs to a later resolution.
template<class Follow>
void inline_targets(const Game &game, const Instruction &i, Follow follow) {
    auto visit = [&](const Name &name, Link link) {
        if (link == Link::direct || link == Link::addressed) follow(game.definition(name));
    };
    dependencies(game, i, PathScope::authoring, visit, [](const Name &, Number) {});
}

// A cycle through a computed key is only established by a live choice.
template<class Follow>
bool synchronous(const Game &game, const Instruction &i, Follow follow) {
    if (i.op == Op::resolve || (i.op == Op::dispatch && !i.fixed_route)) return false;

    inline_targets(game, i, follow);
    return true;
}

class Frontier {
    std::vector<const Name *> pending, replacements;
    PathCoverage &coverage;
    PathScope scope;

    void add(const Name &name) {
        if (coverage.reachable.insert(name).second) pending.push_back(&name);
    }
public:
    Frontier(const Game &game, PathScope mode, PathCoverage &visited) : coverage(visited), scope(mode) {
        if (scope==PathScope::match && !game.history.roots.empty()) {
            for (const auto &key:game.history.roots) {
                const auto &kind=game.definition(key).signature.kind;
                check(kind=="query" || kind=="command" || kind=="interrupt","invalid match root "+key);
                add(key);
            }
            return;
        }
        for (const auto &[name,d]:game.definitions) {
            const auto &kind=d.signature.kind;
            if (kind=="command" || kind=="interrupt" || (scope==PathScope::match && kind=="query")) add(name);
        }
    }

    void follow(const Name &name, Link link) {
        // Visit ordinary calls first to preserve existing aggregate slot order.
        if (link==Link::replacement && scope==PathScope::match) replacements.push_back(&name);
        else add(name);
    }

    const Name *next() {
        while (pending.empty() && !replacements.empty()) {
            add(*replacements.back());
            replacements.pop_back();
            if (!pending.empty()) coverage.extended_by_rewrite=true;
        }
        if (pending.empty()) return nullptr;
        auto key=pending.back();
        pending.pop_back();
        return key;
    }
};
}

// The target owns the reaction list. The specific rule owns calls in its body.
template<class Catalog, class Observer>
PathCoverage walk_paths(Catalog &game, PathScope scope, Observer &observer) {
    PathCoverage visited;
    paths::Frontier frontier(game,scope,visited);
    while (const auto *root=frontier.next()) {
        auto &d=game.definitions.at(*root);
        auto scan=[&](const Name &owner, auto &code) {
            auto follow=[&](const Name &name, Link link) {
                frontier.follow(name,link);
                observer.link(*root,owner,name,link);
            };
            auto missing=[&](const Name &family, Number key) { observer.missing(owner,family,key); };
            for (auto &i:code) {
                paths::dependencies(game,i,scope,follow,missing);
                observer.visit(*root,owner,i);
            }
        };
        scan(d.signature.name,d.body);
        for (auto rules:{&d.before,&d.after})
            for (auto &rule:*rules) scan(rule.name,rule.code);
    }
    return visited;
}
}
