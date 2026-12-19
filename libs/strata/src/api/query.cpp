// Queries can append temporary evidence and collections, but admission forbids state changes.
// Roll back just those suffixes so inspection cost does not scale with accumulated history.
#include "api/boundary.hpp"
#include <algorithm>
using namespace strata;

namespace {
class QueryScope {
    World &world;
    const size_t rows, lists;
    const Number watermark;
    Snapshot<Reduction> measures;
    Snapshot<Number> cursors;
public:
    explicit QueryScope(World &w) : world(w), rows(w.journal.size()), lists(w.lists.size()), watermark(w.watermark), measures(w.measures), cursors(w.cursors) {}
    ~QueryScope() {
        world.truncate(rows);
        while (world.lists.size() > lists) world.lists.pop_back();
        world.watermark = watermark;
        world.measures=std::move(measures);
        world.cursors=std::move(cursors);
    }
};

Number evaluate(Runtime &rt, const Name &name, const Number *args, uint32_t n, Type kind) {
    rt.world.validate(Type::reference, rt.actor);
    rt.world.game->check_root(name);
    const auto &sig = rt.world.game->definition(name).signature;
    check(sig.kind == "query", "expected query");
    const bool collection = collection_type(sig.output);
    if (kind == Type::none) check(!collection, "expected scalar query");
    else if (kind == Type::list) check(collection, "expected collection query");
    else check(sig.output == kind, "unexpected query result type");
    check(n == sig.params.size() && (!n || args), "invalid arguments");
    rt.inspecting = true;
    rt.enter(sig.name, n ? Args(args, args+n) : Args{}, 0);
    const auto result = rt.run();
    if (rt.blocked.status) throw Rejection(rt.blocked);
    return result;
}
}

st_verdict strata::inspect_query(World &world, Number actor, const Input &input) {
    QueryScope scope(world);
    Runtime rt{world,actor};
    if (evaluate(rt,input.name,input.args.data(),input.args.size(),Type::boolean))
        return {ST_ALLOWED,0,nullptr,nullptr,nullptr,0,0};
    if (rt.feedback.status) return rt.feedback;
    return {ST_BLOCKED,0,world.game->definition(input.name).signature.name.c_str(),nullptr,nullptr,0,0};
}

namespace {
Answer query(const st_session &session, Number actor, const st_candidate &item, RequestKind kind) {
    auto &world = session.value;
    session.lookups.at(world.revision);
    return session.lookups.get(actor,kind,item,[&] {
        Answer answer;
        answer.decision.status = ST_ALLOWED;
        const auto name = text(item.name);
        const bool list = kind == RequestKind::list;
        {
            QueryScope scope(world);
            Runtime rt{world,actor};
            auto value = evaluate(rt,name,item.values,item.count,list ? Type::list : Type::none);
            if (list) answer.items = std::make_shared<const Args>(world.items(value));
            else answer.value = value;
        }
        if (world.game->definition(name).signature.output == Type::event) world.position(answer.value);
        return answer;
    });
}
}

int st_query(const st_session *s, Number actor, const char *key, const Number *args, uint32_t n, Number *out) {
    return status([&] {
        auto &value = required(out);
        value = query(required(s),actor,{key,args,n,1},RequestKind::scalar).value;
    });
}

int st_query_items(const st_session *s, Number actor, const char *key, const Number *args, uint32_t n,
                   Number *out, uint32_t capacity, uint32_t *length) {
    return status([&] {
        auto &size = required(length);
        auto answer = query(required(s),actor,{key,args,n,1},RequestKind::list);
        const auto &items = *answer.items;
        size = uint32_t(items.size());
        if (!out) return;
        check(capacity >= items.size(), "small query buffer");
        std::copy(items.begin(),items.end(),out);
    });
}
