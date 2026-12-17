// Encode labels once in first-use order. Preserve every row and edge, including write attempts and reaction parents.
#pragma once
#include "session/storage/packed.hpp"

namespace strata::codec {
struct Encoder {
    Writer &io;
    std::unordered_map<std::string_view,size_t> words{};

    void label(const Name &s) {
        auto [it,fresh]=words.try_emplace(s,words.size());
        put(io,it->second);
        if (fresh) io.string(s);
    }
    void row(const Entry &e) {
        put(io,e.revision);
        put(io,e.parent);
        number(io,e.actor);
        label(e.kind);
        label(e.name);
        label(e.member);
        number(io,e.subject);
        number(io,e.before);
        number(io,e.after);
        put(io,e.reference);
        number(io,e.serial);
        arguments(io,e.args);
    }
};

struct Decoder {
    Reader &io;
    std::vector<Name> words{};

    Name label() {
        auto key=get(io);
        check(key<=words.size(),"invalid journal label");
        if (key==words.size()) io.string(words.emplace_back());
        return words[key];
    }
    Draft row() {
        Draft e{get(io),get(io),number(io),label(),label(),label()};
        e.subject=number(io);
        e.before=number(io);
        e.after=number(io);
        e.reference=get(io);
        e.serial=number(io);
        e.args=arguments(io);
        return e;
    }
};

template<class IO,class Row> void fixed(IO &io,Row &e) {
    record(io,e.revision,e.parent,e.actor,e.kind,e.name,e.member,
           e.subject,e.before,e.after,e.reference,e.serial);
    sequence(io,e.args);
}

inline void journal(Writer &io,const Journal &rows,bool packed) {
    size_t n=rows.size();
    io.integer(n);
    Encoder encoder{io};
    for (size_t i=0;i<n;++i) {
        if (packed) encoder.row(rows[i]);
        else fixed(io,rows[i]);
    }
}

inline void journal(Reader &io,Journal &rows,bool packed) {
    size_t n;
    io.integer(n);
    check(n<=io.left/(packed ? 12 : 96) && n<=INT32_MAX,"invalid journal length");
    Decoder decoder{io};
    for (size_t i=0;i<n;++i) {
        if (packed) rows.push_back(decoder.row());
        else {
            Draft row{};
            fixed(io,row);
            rows.push_back(std::move(row));
        }
    }
}
}
