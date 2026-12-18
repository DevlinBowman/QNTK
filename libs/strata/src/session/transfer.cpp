// Use the same checkpoint layout and integrity checks for a single buffer and incremental transfers.
#include "session/layout.hpp"
#include "api/boundary.hpp"

namespace strata {
void rebuild(World &);

static uint64_t encode(codec::Writer &io,World &world) {
    auto catalog = world.game->digest;
    const bool packed=world.game->history.compact();
    io.bytes(packed ? "STRATA06" : "STRATA05",8);
    io.integer(catalog);
    checkpoint(io,world,packed);
    return io.checksum();
}

static Name save(World &world, st_sink sink=nullptr, void *context=nullptr) {
    codec::Writer io{{},sink,context};
    auto sum=encode(io,world);
    io.integer(sum);
    io.flush();
    return std::move(io.data);
}

// Use the checkpoint codec as the sole definition of durable state. Digest
// blocks as they fill so verification also works beyond the buffer size limit.
static uint64_t state_digest(World &world) {
    auto io=codec::Writer::hashing();
    return encode(io,world);
}

// Earlier compact saves preserved every handle. An automatic session can resume their
// exact policy without weakening catalog verification or changing its own frozen plan.
static std::shared_ptr<const Game> matching_catalog(const World &base,uint64_t digest) {
    if (digest==base.game->digest) return base.game;
    const auto &plan=base.game->history;
    check(plan.compact() && !plan.explicit_collections && plan.published_only,"catalog mismatch");
    auto legacy=std::make_shared<Game>(*base.game);
    legacy->history.published_only=false;
    legacy->digest=fingerprint(*legacy);
    check(legacy->digest==digest,"catalog mismatch");
    return legacy;
}

static World restore(const World &base, codec::Reader &io) {
    char version[8];
    io.bytes(version,8);
    bool packed=!std::memcmp(version,"STRATA06",8);
    check(packed || !std::memcmp(version,"STRATA05",8), "unsupported checkpoint version");
    uint64_t catalog;
    io.integer(catalog);
    World loaded(matching_catalog(base,catalog));
    const auto &plan=loaded.game->history;
    check(packed ? plan.compact() : !plan.published_only,"incompatible checkpoint layout");
    checkpoint(io,loaded,packed);
    check(!loaded.suspended.read().empty() || loaded.lists.size()==loaded.lists.settled(),"unsettled collections");
    check(!io.left,"trailing data");
    if (io.source) {
        char footer[8];
        check(io.source(io.context,footer,8)==1,"checkpoint read failed");
        codec::Reader tail{footer,8};
        uint64_t sum;
        tail.integer(sum);
        check(sum==io.hash,"checkpoint checksum mismatch");
    }
    rebuild(loaded);
    return loaded;
}
}
using namespace strata;
st_session *st_replay(const st_session *s, Position omit) {
    return protect([&] {
        auto &source=required(s).value;
        auto branch=replay(source,omit);
        if (!omit) check(state_digest(source)==state_digest(branch),"replay diverged");
        return new st_session{std::move(branch)};
    });
}

int st_save(st_session *s, char *out, uint32_t cap, uint32_t *length) {
    return status([&] {
        auto &session = required(s);
        if (session.measured.empty() || session.measured_at != session.value.revision) {
            session.measured = save(session.value);
            session.measured_at = session.value.revision;
        }
        required(length) = uint32_t(session.measured.size());
        if (!out) return;
        check(cap >= session.measured.size(), "small checkpoint buffer");
        std::memcpy(out, session.measured.data(), session.measured.size());
        Name{}.swap(session.measured);
    });
}

st_session *st_restore(const st_session *base, const char *data, uint32_t n) {
    return protect([&] {
        check(data && n >= 24 && n <= codec::limit,"invalid checkpoint size");
        check(!std::memcmp(data,"STRATA05",8) || !std::memcmp(data,"STRATA06",8),"unsupported checkpoint version");
        codec::Reader tail{data+n-8,8};
        uint64_t sum;
        tail.integer(sum);
        check(sum==codec::digest(data,n-8),"checkpoint checksum mismatch");
        codec::Reader io{data,n-8};
        return new st_session{restore(required(base).value,io)};
    });
}

int st_save_stream(st_session *s, st_sink sink, void *context) {
    return status([&] {
        check(sink,"missing checkpoint writer");
        save(required(s).value,sink,context);
    });
}

st_session *st_restore_stream(const st_session *base, uint64_t n, st_source source, void *context) {
    return protect([&] {
        check(source && n>=24 && n<=SIZE_MAX,"invalid checkpoint stream");
        codec::Reader io{nullptr,size_t(n-8),source,context};
        return new st_session{restore(required(base).value,io)};
    });
}
