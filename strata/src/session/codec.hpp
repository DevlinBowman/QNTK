// One layout describes both sides of a trusted checkpoint. The base layout uses little-endian fixed widths.
#pragma once
#include "runtime/world.hpp"
#include <type_traits>
#include <limits>
#include <cstring>
#include <algorithm>

namespace strata::codec {
constexpr size_t limit = 64 * 1024 * 1024;
constexpr size_t block = 64 * 1024;
constexpr uint64_t initial = 14695981039346656037ULL;
inline uint64_t digest(const char *bytes, size_t n, uint64_t hash = initial) {
    for (size_t i = 0; i < n; ++i) hash = (hash ^ uint8_t(bytes[i])) * 1099511628211ULL;
    return hash;
}

struct Writer {
    Name data;
    st_sink sink = nullptr;
    void *context = nullptr;
    uint64_t hash = initial;
    // Fingerprints and replay need only the checksum. Use the same block
    // boundaries as streamed saves and discard each block after hashing.
    static Writer hashing() {
        return Writer{{},[](void *,const char *,uint32_t){ return 1; }};
    }
    uint64_t checksum() const {
        return digest(data.data(),data.size(),hash);
    }
    void flush() {
        if (!sink || data.empty()) return;
        hash = checksum();
        check(sink(context,data.data(),uint32_t(data.size()))==1,"checkpoint write failed");
        data.clear();
    }
    void bytes(const char *src, size_t n) {
        if (!sink) {
            check(n <= limit-data.size(), "checkpoint too large");
            data.append(src,n);
            return;
        }
        while (n) {
            size_t count = std::min(n,block-data.size());
            data.append(src,count);
            if (data.size()==block) flush();
            n -= count;
            src += count;
        }
    }
    template<class T> void integer(T &v) {
        uint64_t bits = uint64_t(v);
        char encoded[8];
        for (unsigned n = 0; n < 8; ++n) encoded[n]=char(bits >> (n * 8));
        bytes(encoded,8);
    }
    void string(const Name &s) {
        size_t n = s.size();
        integer(n);
        bytes(s.data(),n);
    }
};
struct Reader {
    const char *data;
    size_t left;
    st_source source = nullptr;
    void *context = nullptr;
    uint64_t hash = initial;
    Name buffer{};
    size_t available = 0;

    void refill() {
        available = std::min(left,block);
        buffer.resize(available);
        check(source(context,buffer.data(),uint32_t(available))==1,"checkpoint read failed");
        data = buffer.data();
        hash = digest(data,available,hash);
    }
    void bytes(char *out,size_t n) {
        check(n<=left,"incomplete checkpoint");
        while (n) {
            if (source && !available) refill();
            size_t count = source ? std::min(n,available) : n;
            std::memcpy(out,data,count);
            if (source) available -= count;
            data += count;
            out += count;
            n -= count;
            left -= count;
        }
    }
    template<class T> void integer(T &v) {
        char encoded[8];
        bytes(encoded,8);
        uint64_t bits = 0;
        for (unsigned n = 0; n < 8; ++n) bits |= uint64_t(uint8_t(encoded[n])) << (n * 8);
        v = static_cast<T>(bits);
        check(uint64_t(v) == bits, "invalid integer encoding");
    }
    void string(Name &s) {
        size_t n;
        integer(n);
        check(n <= left && n <= limit, "truncated text");
        s.resize(n);
        bytes(s.data(),n);
    }
};

template<class IO, class T> void value(IO &io, T &v) {
    if constexpr (std::is_integral_v<T>) io.integer(v);
    else if constexpr (std::is_same_v<std::remove_const_t<T>, Name>) io.string(v);
    else if constexpr (std::is_same_v<T, Address>) {
        io.integer(v.first);
        io.string(v.second);
    } else fields(io, v);
}
template<class IO, class... T> void record(IO &io, T &...fields) {
    (value(io, fields), ...);
}
template<class IO, class T> void sequence(IO &io, T &v) {
    size_t size = v.size();
    io.integer(size);
    if constexpr (std::is_same_v<IO, Reader>) {
        check(size <= io.left / 8, "invalid sequence length");
        v.clear();
        for (size_t i = 0; i < size; ++i) {
            v.emplace_back();
            value(io, v.back());
        }
    } else for (auto &item : v) value(io, item);
}
template<class IO, class K, class V> void dictionary(IO &io, std::map<K,V> &m) {
    size_t n = m.size();
    io.integer(n);
    if constexpr (std::is_same_v<IO, Reader>) {
        m.clear();
        for (size_t i = 0; i < n; ++i) {
            K key;
            V item;
            record(io, key, item);
            check(m.emplace(key, item).second, "duplicate entry");
        }
    } else for (auto &[key, item] : m) {
        K copy = key;
        record(io, copy, item);
    }
}
}
