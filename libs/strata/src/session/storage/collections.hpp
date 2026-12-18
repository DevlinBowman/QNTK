// Version six separates logical slots from immutable contents and saves a paused command's unpublished suffix.
#pragma once
#include "session/storage/packed.hpp"

namespace strata::codec {
inline void collections(Writer &io,const Collections &store,bool packed,bool) {
    if (!packed) {
        auto n=store.size();
        io.integer(n);
        for (size_t i=0;i<n;++i) sequence(io,store[i]);
        return;
    }
    put(io,store.distinct());
    for (size_t i=0;i<store.distinct();++i) arguments(io,store.payload(i));
    put(io,store.settled());
    for (size_t i=0;i<store.settled();++i) put(io,int64_t(store.slot(i))+1);
    put(io,store.size()-store.settled());
    for (size_t i=store.settled();i<store.size();++i) arguments(io,store[i]);
}

inline void legacy(Reader &io,Collections &store) {
    size_t n;
    io.integer(n);
    check(n>0 && n<=INT32_MAX && (io.source || n<=limit/8),"invalid lists");
    check(n<=io.left/8,"missing lists");
    for (size_t i=0;i<n;++i) {
        Args items;
        sequence(io,items);
        store.emplace_back(std::move(items));
    }
    store.settle({});
}

inline void collections(Reader &io,Collections &store,bool packed,bool published) {
    store={};
    if (!packed) return legacy(io,store);
    auto values=get(io);
    check(values && values<=INT32_MAX && values<=io.left,"invalid collection table");
    for (size_t i=0;i<values;++i) store.restore_value(arguments(io));
    check(store.payload(0).empty(),"invalid empty collection");
    auto slots=get(io);
    check(slots>=values && slots<=INT32_MAX && slots<=io.left,"invalid lists");
    size_t next=1;
    for (size_t i=0;i<slots;++i) {
        auto code=get(io);
        check((code || published) && code<=next && (i || code==1),"invalid collection slot");
        if (code==next) ++next;
        store.restore_slot(Number(code)-1);
    }
    check(next==values+1,"unused collection value");
    auto pending=get(io);
    check(pending<=INT32_MAX-slots && pending<=io.left,"invalid pending collections");
    for (size_t i=0;i<pending;++i) store.emplace_back(arguments(io));
}
}
