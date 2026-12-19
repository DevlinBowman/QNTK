// Diagnose reachable schedules against admitted rank tables. Each finding
// borrows names from the frozen catalog, never from traversal scratch space.
#include "catalog/paths.hpp"

namespace strata {
namespace {
struct Checks {
    std::vector<st_path_issue> *out;
    std::map<Name,const Name *> scheduled;
    uint32_t count=0;

    void report(st_path_issue issue) {
        check(count<UINT32_MAX,"too many path findings");
        if (out) out->push_back(issue);
        ++count;
    }
    void link(const Name &, const Name &owner, const Name &target, Link kind) {
        if (kind==Link::queued || kind==Link::replacement) scheduled.emplace(target,&owner);
    }
    void missing(const Name &owner, const Name &family, Number key) {
        report({ST_MISSING_ROUTE_KEY,owner.c_str(),family.c_str(),nullptr,key});
    }
    void visit(const Name &, const Name &, const Instruction &) {}

    void coverage(const Game &game, const std::set<Name> &reachable) {
        for (const auto &[name,definition]:game.definitions) {
            if (!reachable.count(name)) {
                if (definition.signature.kind=="ability")
                    report({ST_UNREACHABLE_ABILITY,name.c_str(),nullptr,nullptr,0});
                continue;
            }
            auto policy=game.ranks.find(name);
            if (policy==game.ranks.end()) continue;
            for (const auto &[target,via]:scheduled) {
                if (policy->second.count(target)) continue;
                const auto &operation=game.definition(target).signature.name;
                report({ST_UNRANKED_WORK,name.c_str(),operation.c_str(),via->c_str(),0});
            }
        }
    }
};
}

uint32_t check_paths(const Game &game, std::vector<st_path_issue> *issues) {
    Checks report{issues,{}};
    for (const auto &cycle:query_cycles(game)) {
        for (size_t i=1;i<cycle.size();++i)
            report.report({ST_QUERY_CYCLE_EDGE,cycle[i-1]->c_str(),cycle[i]->c_str(),nullptr,0});
    }
    auto paths=walk_paths(game,PathScope::authoring,report);
    report.coverage(game,paths.reachable);
    return report.count;
}
}
