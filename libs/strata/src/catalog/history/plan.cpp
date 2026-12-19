// Derive evidence requirements from every reachable program, including reactions and dynamic route targets.
#include "catalog/error.hpp"
#include "catalog/history/measure.hpp"

namespace strata {
void Game::check_root(const Name &key) const {
    check(history.roots.empty() || history.roots.count(key),"operation outside match roots: "+key);
}

namespace {
struct Scan {
    Game &game;
    HistoryPlan &plan;
    std::vector<Name> pending;
    std::map<std::pair<Name,Name>,size_t> measures;

    bool query_cursor = false;

    void follow(const Name &key) {
        if (plan.reachable.insert(key).second) pending.push_back(key);
    }
    void visit(const Name &target,const Name &owner,Instruction &i) {
        if (i.op==Op::historical) plan.historical_fields.insert(i.member);
        if (i.op==Op::at_position) plan.historical_fields.insert(i.name);
        if (i.op==Op::changed) plan.changed_fields.insert(i.name);
        if (i.op==Op::created_since || i.op==Op::retired_since) plan.lifecycle_changes=true;
        switch (i.op) {
        case Op::dispatch: case Op::enqueue_by:
            for (const auto &route:game.routes.at(i.name)) {
                follow(route.second);
                if (game.result_sources.count(route.second)) plan.readers[target].insert("direct results");
            }
            break;
        case Op::invoke: case Op::queue: case Op::enqueue: case Op::attempt: case Op::permits: case Op::emit:
            follow(i.name);
            if (game.result_sources.count(i.name)) plan.readers[target].insert("direct results");
            break;
        case Op::publish:
            follow(i.name);
            plan.addressed.insert(i.name);
            break;
        case Op::collect_fact: case Op::again:
            follow(i.name);
            plan.readers[i.name].insert(owner+" (addressed)");
            break;
        case Op::retract:
            plan.undo=true;
            plan.corrections.insert(i.member);
            plan.readers[i.name].insert(owner);
            break;
        case Op::last: case Op::historical: case Op::seen: case Op::history: case Op::history_by:
        case Op::history_through: case Op::event_arg: case Op::event_count: case Op::event_result:
        case Op::ancestor: case Op::events: case Op::events_by: case Op::count_by: case Op::results:
        case Op::outcomes: case Op::is_event:
            plan.readers[i.name].insert(owner);
            break;
        case Op::cursor:
            if (game.definition(target).signature.kind=="query") {
                query_cursor=true;
                plan.addressed.insert(target);
            }
            break;
        case Op::anchor: plan.addressed.insert(target); break;
        case Op::measure: bind_measure(game,i,owner,measures); break;
        default: break;
        }
    }
    void run() {
        if (plan.roots.empty()) {
            for (const auto &[name,d]:game.definitions) {
                const auto &kind=d.signature.kind;
                if (kind=="command" || kind=="query" || kind=="interrupt") follow(name);
            }
        } else for (const auto &key:plan.roots) {
            const auto &kind=game.definition(key).signature.kind;
            check(kind=="query" || kind=="command" || kind=="interrupt","invalid match root "+key);
            follow(key);
        }
        while (!pending.empty()) {
            const Name key=pending.back();
            pending.pop_back();
            auto &d=game.definitions.at(key);
            for (auto &i:d.body) visit(key,key,i);
            for (auto rules:{&d.before,&d.after})
                for (auto &rule:*rules) for (auto &i:rule.code) visit(key,rule.name,i);
        }
    }
};

void conflict(const Name &key,const Name &period,const Name &why) {
    throw CatalogError("history.lifetime_conflict",key,
        key+" cannot expire at "+period+". Required by "+why+". Extend retention or narrow the reader.");
}

// A scoped correction cannot traverse a fact outside its permitted set.
bool crosses_checkpoint(const Game &game,const Name &period) {
    const auto &closing=game.history.periods.at(period);
    for (const auto &scope:game.history.corrections)
        if (scope.empty() || game.takebacks.at(scope).facts.count(closing)) return true;
    return false;
}

void configure(Game &game) {
    auto &p=game.history;
    if (!p.explicit_collections) p.published_only=p.compact();
    check(!p.published_only || p.compact(),"inspection preserves all collection handles");
    for (const auto &name:p.historical_fields) game.field(name);
    check(p.periods.size()==p.openings.size(),"incomplete history periods");
    for (const auto &[id,stop]:p.periods) {
        check(p.openings.count(id) && p.openings.at(id)!=stop,"invalid history period "+id);
        for (const auto &key:{p.openings.at(id),stop}) {
            check(game.definition(key).signature.kind=="fact","period boundary must be a fact");
            p.readers[key].insert(id+" boundary");
        }
    }
    for (const auto &[key,period]:p.retain) {
        game.definition(key);
        if (period=="match") p.readers[key].insert("host");
        else {
            check(p.periods.count(period),"unknown history period "+period);
            auto it=p.limits.find(key);
            if (it!=p.limits.end() && it->second!=period) conflict(key,it->second,"host through "+period);
            if (p.compact() && !crosses_checkpoint(game,period) && !p.readers.count(key)) p.limits.emplace(key,period);
        }
    }
    for (const auto &[key,period]:p.limits) {
        const auto &d=game.definition(key);
        check(p.periods.count(period),"unknown history period "+period);
        if (!p.compact()) conflict(key,period,"inspection");
        if (d.signature.kind!="fact") conflict(key,period,"execution structure");
        if (p.readers.count(key)) conflict(key,period,*p.readers.at(key).begin());
        if (crosses_checkpoint(game,period)) conflict(key,period,"takeback verification");
    }
}

// A caller can observe even a temporary completion through history or a cursor.
bool direct_read(const Game &game,const Definition &d) {
    const auto &s=d.signature;
    const auto &body=d.body;
    const auto &p=game.history;
    return s.kind=="query" && s.params.size()==1 && s.params.front().type==Type::reference &&
        body.size()==3 && body[0].op==Op::arg && body[1].op==Op::get && body[2].op==Op::finish &&
        d.scope.empty() && d.before.empty() && d.after.empty() &&
        !p.readers.count(s.name) && !p.addressed.count(s.name) &&
        !p.updates.count(s.name) && !game.result_sources.count(s.name);
}

void explain(HistoryPlan &p, Definition &d) {
    const auto &key=d.signature.name;
    auto &why=p.reasons[key];
    for (const auto &owner:p.readers[key]) why+=(why.empty()?"":", ")+owner;
    if (!p.compact()) why+=" inspection";
    else if (!d.before.empty() || !d.after.empty() || !d.scope.empty()) why+=" execution ancestry";
    else if (p.limits.count(key)) why+=" checkpoint";
    else if (d.signature.kind=="fact" && p.undo) why+=" takeback";
    else if (p.addressed.count(key)) why+=" published identity";
    else if (d.signature.kind!="query" && d.signature.kind!="fact") why+=" execution";
    d.transient=why.empty();
    if (d.transient) why="no retained reader";
    if (why.front()==' ') why.erase(0,1);
    if (p.summaries.count(key)) why+=","+p.summaries.at(key);
    if (!p.reachable.count(key)) why+=" (outside match)";
}
}

void Game::compile_history() {
    Scan scan{*this,history,{},{}};
    scan.run();
    configure(*this);
    for (auto &[key,d]:definitions) {
        d.inspect_field=!scan.query_cursor && direct_read(*this,d);
        explain(history,d);
        history.order.push_back(key);
    }
}
}
