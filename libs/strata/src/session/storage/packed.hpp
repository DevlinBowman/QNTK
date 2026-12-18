// Use bounded base-128 integers for dense evidence. Signed values alternate positive and negative magnitudes.
#pragma once
#include "session/codec.hpp"

namespace strata::codec {
inline void put(Writer &io,uint64_t n) {
    char bytes[10];
    size_t used=0;
    while (n>=128) {
        bytes[used++]=char(128|(n&127));
        n>>=7;
    }
    bytes[used++]=char(n);
    io.bytes(bytes,used);
}

inline uint64_t get(Reader &io) {
    uint64_t value=0;
    // At shift 63 the range check admits only a terminating byte.
    for (unsigned shift=0;;shift+=7) {
        char c;
        io.bytes(&c,1);
        auto b=uint8_t(c);
        check(shift<63 || b<=1,"oversized packed integer");
        value|=uint64_t(b&127)<<shift;
        if (b<128) {
            check(!shift || b,"noncanonical packed integer");
            return value;
        }
    }
}

inline void number(Writer &io,Number n) {
    put(io,n<0 ? -2*int64_t(n)-1 : 2*int64_t(n));
}

inline Number number(Reader &io) {
    auto n=get(io);
    check(n<=UINT32_MAX,"invalid packed number");
    return n&1 ? -Number(n>>1)-1 : Number(n>>1);
}

inline void arguments(Writer &io,const Args &items) {
    put(io,items.size());
    for (auto n:items) number(io,n);
}

inline Args arguments(Reader &io) {
    auto count=get(io);
    check(count<=io.left && count<=65536,"invalid packed sequence");
    Args result;
    result.reserve(count);
    for (size_t i=0;i<count;++i) result.push_back(number(io));
    return result;
}
}
