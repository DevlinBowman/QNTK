// Publish an isolated draft only on success. All historical reads are detached from live state.
#include "api/admission.hpp"
#include "catalog/paths.hpp"
#include <algorithm>
using namespace strata;

st_session *st_open(const st_game *g) {
    return protect([&] {
        auto &game = required(g).value;
        admit(nullptr,[&] { game.ready(); });
        auto frozen = std::make_shared<Game>(game);
        admit(nullptr,[&] {
            check_recursion(*frozen);
            frozen->compile_history();
        });
        frozen->digest = fingerprint(*frozen);
        return new st_session{World(std::move(frozen))};
    });
}

st_session *st_fork(const st_session *s) {
    return protect([&] { return new st_session{required(s).value}; });
}
void st_close(st_session *s) { delete s; }
Position st_revision(const st_session *s) { return s ? s->value.revision : 0; }
Position st_size(const st_session *s) { return s ? s->value.journal.size() : 0; }

int st_read(const st_session *s, Position pos, st_row *out) {
    return status([&] {
        const auto &e = required(s).value.entry(pos);
        required(out) = {pos, e.revision, e.parent, e.reference, e.actor, e.subject, e.before, e.after,
                         e.kind.c_str(), e.name.c_str(), e.member.c_str(), uint32_t(e.args.size())};
    });
}

int st_argument(const st_session *s, Position pos, uint32_t index, Number *out) {
    return status([&] { required(out) = required(s).value.entry(pos).args.at(index); });
}

int st_at(const st_session *s, Position pos, Number id, const char *key, Number *out) {
    return status([&] { required(out) = required(s).value.at(pos, id, text(key)); });
}

int st_event_at(const st_session *s, Position pos, st_event *out) {
    return status([&] { required(out) = required(s).value.event(pos); });
}

int st_event_position(const st_session *s, st_event event, Position *pos) {
    return status([&] { required(pos) = required(s).value.position(event); });
}

int st_event_lineage(const st_session *s, st_event event, st_context *context, st_event *packet, st_event *work) {
    return status([&] {
        const auto &world = required(s).value;
        const auto row = world.lineage(world.position(event));
        required(context) = row.context;
        required(packet) = world.event(row.packet);
        required(work) = world.event(row.work);
    });
}

int st_event_packet(const st_session *s, st_event event, st_event *out) {
    return status([&] {
        const auto &world = required(s).value;
        required(out) = world.event(world.packet_of(world.position(event)));
    });
}

int st_event_work(const st_session *s, st_event event, st_event *out) {
    return status([&] {
        const auto &world = required(s).value;
        required(out) = world.event(world.resolving_work(world.position(event)));
    });
}

int st_resolving_work(const st_session *s, st_event *out) {
    return status([&] {
        const auto &world = required(s).value;
        const auto &waits = world.suspended.read();
        const auto request = waits.empty() ? 0 : waits.back().request.id;
        required(out) = world.event(world.resolving_work(request));
    });
}

int st_event_context(const st_session *s, st_event event, st_context *out) {
    return status([&] {
        const auto &world = required(s).value;
        required(out) = world.context(world.position(event));
    });
}

int st_group_member(const st_session *s, st_event group, uint32_t ordinal, st_event *out) {
    return status([&] {
        const auto &world = required(s).value;
        required(out) = world.group_member(world.position(group),ordinal);
    });
}

int st_events(const st_session *s, const char *name, st_event since, st_event through,
              st_event *items, uint32_t capacity, uint32_t *count) {
    return status([&] {
        const auto &world = required(s).value;
        auto key = text(name);
        check(!world.game->definition(key).transient,"history unavailable for "+key);
        auto values = world.window(key,world.position(since),world.position(through));
        required(count) = uint32_t(values.size());
        if (!items) return;
        check(capacity >= values.size(),"event buffer too small");
        std::copy(values.begin(),values.end(),items);
    });
}

int st_work_state(const st_session *s, st_event work, st_work_progress *out) {
    return status([&] { required(out) = required(s).value.work_state(work); });
}

int st_work_issue(const st_session *s, st_event work, uint32_t ordinal, st_event *out) {
    return status([&] {
        const auto &world = required(s).value;
        check(ordinal > 0,"expected positive issue ordinal");
        const auto it = world.work_issues.find(world.work_origin(work));
        if (it == world.work_issues.end() || ordinal > it->second.size()) required(out) = 0;
        else required(out) = world.event(it->second[it->second.size()-ordinal]);
    });
}

int st_work_control(const st_session *s, st_event work, st_event through, st_work_control_info *out) {
    return status([&] { required(out) = required(s).value.work_control(work,through); });
}

int st_work(const st_session *s, st_event event, st_work_info *out, Number *args, uint32_t capacity) {
    return status([&] {
        const auto &w = required(s).value;
        auto index = w.locate_work(event);
        check(index < w.queue.read().size(),"inactive pending work");
        const auto &item = w.queue.read()[index];
        const auto &name = w.game->definition(item.name).signature.name;
        check(!args || capacity >= item.args.size(),"work buffer too small");
        required(out) = {name.c_str(),item.owner,item.link,uint32_t(w.queue.read().size()-index),uint32_t(item.args.size())};
        if (args) std::copy(item.args.begin(),item.args.end(),args);
    });
}
