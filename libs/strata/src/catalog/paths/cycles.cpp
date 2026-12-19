// Trace synchronous calls in the admitted catalog. A nonrecursive declaration
// forbids re-entry. Ordinary queries only warn about unconditional call cycles.
#include "catalog/error.hpp"
#include "catalog/paths.hpp"

namespace strata {
namespace {
struct Edge {
    const Definition *target;
    const Name *rule;
};
struct Edges {
    std::vector<Edge> calls;
    bool dynamic=false;
};

struct Calls {
    const Game &game;
    bool eager;
    std::map<const Definition *,Edges> cache;

    bool scan(const Program &code, const Name *rule, Edges &edges) const {
        auto follow=[&](const Definition &callee) {
            if (!eager || callee.signature.kind=="query") edges.calls.push_back({&callee,rule});
        };
        for (const auto &i:code) {
            if (eager && i.op==Op::guard) return false;
            if (eager && i.conditional) continue;
            if (!paths::synchronous(game,i,follow)) edges.dynamic=true;
        }
        return true;
    }

    const Edges &from(const Definition &d) {
        auto [it,inserted]=cache.try_emplace(&d);
        auto &edges=it->second;
        if (!inserted) return edges;
        for (const auto &r:d.before) if (!scan(r.code,&r.name,edges)) return edges;
        if (!scan(d.body,nullptr,edges)) return edges;
        for (const auto &r:d.after) scan(r.code,&r.name,edges);
        return edges;
    }
};

struct Frame {
    const Definition *operation;
    const std::vector<Edge> &edges;
    size_t next=0;
};

static void reject(const std::vector<Frame> &stack) {
    const auto &root=stack.front().operation->signature.name;
    Name path=root;
    for (const auto &frame:stack) {
        const auto &edge=frame.edges[frame.next-1];
        if (edge.rule) path+=" -> "+*edge.rule;
        path+=" -> "+edge.target->signature.name;
    }
    const auto &last=stack.back();
    const auto *rule=last.edges[last.next-1].rule;
    const auto &caller=rule ? *rule : last.operation->signature.name;
    CatalogError error("compile.recursive_call",caller,"recursive call "+path);
    error.operation=root;
    throw error;
}

// A downstream recursive helper can be legitimate. Only a return to the
// protected root violates its contract. Query warnings cover any active loop.
struct Search {
    Calls &calls;
    std::set<const Definition *> done;
    std::vector<QueryCycle> cycles;

    bool visit(const Definition &root) {
        bool dynamic=false;
        std::map<const Definition *,size_t> active;
        std::vector<Frame> stack;
        auto enter=[&](const Definition &d) {
            active[&d]=stack.size();
            const auto &edges=calls.from(d);
            dynamic|=edges.dynamic;
            stack.push_back({&d,edges.calls});
        };
        enter(root);
        while (!stack.empty()) {
            auto &frame=stack.back();
            if (frame.next==frame.edges.size()) {
                done.insert(frame.operation);
                active.erase(frame.operation);
                stack.pop_back();
                continue;
            }
            const auto *next=frame.edges[frame.next++].target;
            if (done.count(next)) continue;
            auto found=active.find(next);
            if (found==active.end()) enter(*next);
            else if (calls.eager) {
                auto &path=cycles.emplace_back();
                for (size_t i=found->second;i<stack.size();++i)
                    path.push_back(&stack[i].operation->signature.name);
                path.push_back(&next->signature.name);
            } else if (next==&root) reject(stack);
        }
        return dynamic;
    }
};
}

void check_recursion(Game &game) {
    Calls calls{game,false,{}};
    for (auto &[name,d]:game.definitions) {
        if (d.recursion!=Recursion::forbidden) continue;
        if (Search{calls,{},{}}.visit(d)) d.recursion=Recursion::guarded;
    }
}

std::vector<QueryCycle> query_cycles(const Game &game) {
    Calls calls{game,true,{}};
    Search search{calls,{},{}};
    for (const auto &[name,d]:game.definitions)
        if (d.signature.kind=="query" && !search.done.count(&d)) search.visit(d);
    return std::move(search.cycles);
}
}
