// Use the frozen instruction graph both for publication ownership and for
// inspecting calls across ownership boundaries. A trial never commits.
#include "catalog/paths.hpp"

namespace strata {
namespace {
struct Walk {
    const Game &game;
    std::vector<st_consequence> *edges;
    std::set<const Definition *> visited;
    std::vector<const Definition *> pending;
    std::set<Name> facts;

    void scan(const Definition &owner, const Program &program, const char *after = nullptr) {
        uint32_t site = 0;
        for (const auto &instruction : program) {
            ++site;
            if (instruction.op == Op::permits) continue;

            paths::inline_targets(game, instruction, [&](const Definition &child) {
                if (child.signature.kind == "query") return;
                if (edges) {
                    edges->push_back({owner.signature.name.c_str(), child.signature.name.c_str(), after, site});
                } else {
                    if (!child.scope.empty()) return;
                    if (child.signature.kind == "fact") facts.insert(child.signature.name);
                }
                if (visited.insert(&child).second) pending.push_back(&child);
            });
        }
    }

    void run(const Definition &root) {
        check(root.signature.kind == "procedure" || root.signature.kind == "command",
              "expected a procedure or command");
        visited.insert(&root);
        pending.push_back(&root);

        for (size_t i = 0; i < pending.size(); ++i) {
            const auto &owner = *pending[i];
            scan(owner, owner.body);
            // Root reactions occur after completion and cannot supply its outcomes.
            if (edges || &owner != &root) {
                for (const auto &rule : owner.after) scan(owner, rule.code, rule.name.c_str());
            }
        }
    }
};
}

std::set<Name> consequences(const Game &game, const Definition &root) {
    Walk walk{game, nullptr, {}, {}, {}};
    walk.run(root);
    return std::move(walk.facts);
}

std::vector<st_consequence> consequence_edges(const Game &game, const Definition &root) {
    std::vector<st_consequence> edges;
    Walk walk{game, &edges, {}, {}, {}};
    walk.run(root);
    return edges;
}
}
