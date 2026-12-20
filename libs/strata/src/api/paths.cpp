// Copy advisory path findings into a caller-owned buffer after checking capacity.
#include "api/boundary.hpp"
#include "catalog/paths.hpp"
#include <algorithm>

int st_check_paths(const st_session *s, st_path_issue *out, uint32_t capacity, uint32_t *count) {
    return strata::status([&] {
        const auto &game=*strata::required(s).value.game;
        auto &size=strata::required(count);
        std::vector<st_path_issue> issues;
        size=strata::check_paths(game,out ? &issues : nullptr);
        if (!out) return;
        strata::check(capacity>=size,"small path report buffer");
        std::copy(issues.begin(),issues.end(),out);
    });
}

// A trusted host can inspect all structurally possible facts. Authoring
// clients apply the game's field visibility policy to this same answer.
int st_produces(const st_session *s, const char *operation, const char **out,
                uint32_t capacity, uint32_t *count) {
    return strata::status([&] {
        const auto &game = *strata::required(s).value.game;
        const auto &root = game.definition(strata::text(operation));
        auto &size = strata::required(count);
        const auto facts = strata::consequences(game, root);
        size = static_cast<uint32_t>(facts.size());
        if (!out) return;

        strata::check(capacity >= size, "small consequence buffer");
        for (const auto &name : facts) *out++ = game.definition(name).signature.name.c_str();
    });
}

int st_consequences(const st_session *s, const char *operation, st_consequence *out,
                    uint32_t capacity, uint32_t *count) {
    return strata::status([&] {
        const auto &game = *strata::required(s).value.game;
        const auto &root = game.definition(strata::text(operation));
        auto &size = strata::required(count);
        const auto edges = strata::consequence_edges(game, root);
        size = static_cast<uint32_t>(edges.size());
        if (!out) return;

        strata::check(capacity >= size, "small consequence graph buffer");
        std::copy(edges.begin(), edges.end(), out);
    });
}
