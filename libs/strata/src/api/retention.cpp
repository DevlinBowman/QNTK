// Accept host history needs before freezing the rulebook and expose the resulting plan without mutable access.
#include "api/admission.hpp"
using namespace strata;

int st_history(st_game *g, const char *option, const char *name, const char *value) {
    return catalog_status(name,[&] {
        auto &plan=required(g).value.history;
        auto key=identifier(text(name)), arg=text(value), kind=text(option);
        if (kind=="mode") {
            check(key=="gameplay" || key=="replay" || key=="inspection","unknown history mode");
            plan.mode=key;
        } else if (kind=="collections") {
            check(key=="published" || key=="all","unknown collection lifetime");
            plan.explicit_collections=true;
            plan.published_only=key=="published";
        } else if (kind=="field") check(plan.historical_fields.insert(key).second,"duplicate history field");
        else if (kind=="root") check(plan.roots.insert(key).second,"duplicate match root");
        else if (kind=="begin") check(plan.openings.emplace(key,identifier(arg)).second,"duplicate opening");
        else if (kind=="end") check(key!="match" && plan.periods.emplace(key,identifier(arg)).second,"invalid period");
        else if (kind=="retain") check(plan.retain.emplace(key,identifier(arg)).second,"duplicate retention");
        else if (kind=="limit") check(plan.limits.emplace(key,identifier(arg)).second,"duplicate history limit");
        else check(false,"unknown history option");
    });
}

uint64_t st_shared_rows(const st_session *s) { return s ? s->value.journal.shared() : 0; }
uint32_t st_retention_count(const st_session *s) {
    return s ? uint32_t(s->value.game->history.order.size()) : 0;
}

int st_retention_at(const st_session *s,uint32_t index,st_retention *out) {
    return status([&] {
        const auto &g=*required(s).value.game;
        const auto &p=g.history;
        check(index<p.reasons.size(),"unknown retention entry");
        auto it=p.reasons.find(p.order[index]);
        const auto &name=it->first;
        const auto &def=g.definition(name);
        auto limit=p.limits.find(name);
        auto lifetime=def.transient ? "invocation" : limit==p.limits.end() ? "match" : limit->second.c_str();
        required(out)={name.c_str(),lifetime,it->second.c_str(),def.transient,int(p.reachable.count(name))};
    });
}

int st_field_retention(const st_session *s,const char *name,int32_t *deltas,int32_t *changes) {
    return status([&] {
        const auto &game=*required(s).value.game;
        const auto field=text(name);
        game.field(field);
        required(deltas)=s->value.indexes_field(field);
        required(changes)=game.history.changed_fields.count(field);
    });
}

int st_storage(const st_session *s,st_storage_info *out) {
    return status([&] {
        const auto &w=required(s).value;
        st_storage_info info{};
        info.handles=w.lists.size()-1;
        info.pending=w.lists.size()-w.lists.settled();
        info.distinct=w.lists.distinct()-1;
        for (size_t i=1;i<w.lists.settled();++i) if (w.lists.slot(i)<0) ++info.expired;
        for (Position p=1;p<=w.journal.size();++p) if (w.entry(p).kind=="write") ++info.writes;
        for (const auto &field:w.writes)
            for (const auto &subject:field.second) info.deltas+=subject.second.size();
        for (const auto &field:w.changes) info.changes+=field.second.size();
        required(out)=info;
    });
}
