// Advance declarative reductions at publication, before reactions. Rollback owns the same snapshot as the queue.
#include "runtime/world.hpp"

namespace strata {
static void accumulate(const Measure &spec,Totals &totals,const Args &args) {
    const Number key=spec.key.empty()?0:args.at(spec.key_slot);
    auto &n=totals[key];
    if (spec.method=="any") n=1;
    else if (n>=INT32_MIN && n<=INT32_MAX)
        n+=spec.method=="count"?1:args.at(spec.value_slot);
}

void World::observe(const Name &name,const Args &args) {
    const auto &plan=game->history;
    auto changes=plan.updates.find(name);
    if (changes==plan.updates.end()) return;
    auto &buckets=measures.edit();
    for (auto slot:changes->second) {
        const auto &spec=plan.measures[slot];
        auto &state=buckets[slot];
        if (spec.start==name) {
            state.open=true;
            state.current.clear();
        } else if (spec.event==name && (state.open || spec.start.empty())) {
            accumulate(spec,state.current,args);
        }
        if (spec.stop==name) state.previous=state.current;
    }
}

Number World::measure(size_t slot,Number key) const {
    const auto &state=measures.read().at(slot);
    const auto &totals=game->history.measures.at(slot).stop.empty()?state.current:state.previous;
    auto it=totals.find(key);
    if (it==totals.end()) return 0;
    check(it->second>=INT32_MIN && it->second<=INT32_MAX,"integer overflow");
    return Number(it->second);
}
}
