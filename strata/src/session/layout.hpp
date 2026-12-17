// Encode resumable data only. Programs and pointers are always resolved against the already admitted catalog.
#pragma once
#include "session/storage/collections.hpp"
#include "session/storage/journal.hpp"

namespace strata {
template<class IO> void fields(IO &io, Reduction &r) {
    io.integer(r.open);
    codec::dictionary(io,r.current);
    codec::dictionary(io,r.previous);
}
template<class IO> void fields(IO &io, Input &in) {
    codec::record(io, in.actor, in.name, in.answer);
    codec::sequence(io, in.args);
}
template<class IO> void fields(IO &io, Loop &l) {
    codec::record(io, l.list, l.index, l.slot);
    codec::sequence(io, l.output);
}
template<class IO> void fields(IO &io, Frame &f) {
    codec::record(io, f.name, f.anchor, f.parent, f.result, f.controller, f.phase, f.rule, f.pc, f.discard);
    codec::sequence(io, f.original);
    codec::sequence(io, f.args);
    codec::sequence(io, f.stack);
    codec::sequence(io, f.locals);
    codec::sequence(io, f.loops);
}
template<class IO> void fields(IO &io, Work &w) {
    codec::record(io, w.name, w.owner, w.origin, w.link);
    codec::sequence(io, w.args);
}

template<class IO> void fields(IO &io, Execution &pause) {
    auto &q = pause.request;
    codec::record(io, pause.initiator, q.id, q.chooser, q.low, q.high, q.choices, q.name);
    codec::sequence(io, pause.frames);
}

template<class IO> void archive(IO &io, Archive<Input> &rows) {
    size_t n = rows.size();
    io.integer(n);
    if constexpr (std::is_same_v<IO,codec::Reader>) {
        check(n <= io.left / 8,"invalid sequence length");
        for (size_t i=0;i<n;++i) {
            rows.emplace_back();
            fields(io,rows.back());
        }
    } else rows.encode([&](Input &row){ fields(io,row); });
}

template<class IO> void checkpoint(IO &io, World &w,bool packed) {
    codec::record(io, w.revision, w.allocated, w.random, w.watermark);
    codec::dictionary(io, w.reservations);
    codec::dictionary(io, w.state);
    Args alive(w.live.begin(), w.live.end());
    codec::sequence(io, alive);
    if constexpr (std::is_same_v<IO, codec::Reader>) w.live = {alive.begin(), alive.end()};
    codec::collections(io,w.lists,packed,w.game->history.published_only);
    codec::sequence(io, w.suspended.edit());
    codec::sequence(io, w.queue.edit());
    archive(io,w.inputs);
    codec::journal(io,w.journal,packed);
    if (!w.game->history.limits.empty()) codec::sequence(io,w.cursors.edit());
    if (!w.game->history.measures.empty()) {
        codec::sequence(io,w.measures.edit());
        check(w.measures.read().size()==w.game->history.measures.size(),"invalid history measures");
    }
}
}
