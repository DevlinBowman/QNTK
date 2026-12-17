// Freeze a closed set of compatible targets for each trusted dispatch site at setup.
#include "api/admission.hpp"
using namespace strata;

static void compatible(const Signature &first, const Signature &next) {
    check(first.kind == next.kind && first.output == next.output &&
          first.params.size() == next.params.size(), "incompatible route signature");
    for (size_t i = 0; i < first.params.size(); ++i)
        check(first.params[i].type == next.params[i].type && first.params[i].name == next.params[i].name,
              "incompatible route parameter");
}

int st_route(st_game *g, const char *family, Number key, const char *target) {
    return catalog_status(family,[&] {
        auto &game = required(g).value;
        auto name = identifier(text(family));
        const auto &s = game.definition(text(target)).signature;
        check(s.kind == "procedure" || s.kind == "ability" || s.kind == "query", "invalid route target");
        auto &entries = game.routes[name];
        if (!entries.empty()) compatible(game.definition(entries.begin()->second).signature,s);
        check(entries.emplace(key,s.name).second,"duplicate route key");
    });
}

// Rankings share a query but allow heterogeneous argument signatures.
int st_rank(st_game *g, const char *query, const char *operation, Number tier) {
    return catalog_status(query,[&] {
        auto &game = required(g).value;
        const auto &owner = game.definition(text(query));
        check(owner.signature.kind == "query" && owner.body.empty(), "rank before defining the query");
        const auto &target = game.definition(text(operation)).signature;
        check(target.kind == "procedure" || target.kind == "ability", "expected queueable definition");
        check(tier > 0, "expected positive resolution rank");
        check(game.ranks[owner.signature.name].emplace(target.name,tier).second, "duplicate resolution rank");
    });
}
