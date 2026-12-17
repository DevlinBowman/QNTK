// A large ruleset can have a tiny save. Keep catalog identity sensitive to
// the last instruction even when preceding labels exceed the buffer limit.
#pragma once
#include "fixture.hpp"
#include "session/codec.hpp"

static Session large_catalog(char suffix) {
    std::unique_ptr<st_game, decltype(&st_destroy)> g(st_create(),st_destroy);
    expect(g && st_entity(g.get(),1),"catalog entity");
    expect(st_declare(g.get(),"command","Run","","void"),"catalog command");
    Name label(codec::block,'x');
    Name last(1,suffix);
    std::vector<st_code> body;
    for (size_t i=0; i<codec::limit/label.size(); ++i) {
        body.push_back({"bool",nullptr,nullptr,1});
        body.push_back({"require",label.c_str()});
    }
    body.push_back({"bool",nullptr,nullptr,1});
    body.push_back({"require",last.c_str()});
    body.push_back({"return"});
    expect(st_program(g.get(),"body","Run","Run",body.data(),uint32_t(body.size())),"catalog body");
    Session s(st_open(g.get()),st_close);
    expect(bool(s),"open large catalog");
    return s;
}

// Compare with the original single-buffer digest before, at and after
// a flush. A later call must include the pending tail exactly once.
static void checksum_blocks() {
    auto stream=codec::Writer::hashing();
    Name data;
    for (size_t n : {codec::block-1,size_t(1),size_t(1),2*codec::block+11}) {
        Name part(n,char(data.size()%127));
        data.append(part);
        stream.bytes(part.data(),part.size());
        expect(stream.data.size()==data.size()%codec::block,"pending checksum tail");
        expect(stream.checksum()==codec::digest(data.data(),data.size()),"block digest parity");
    }
}

static Name large_catalog_save() {
    auto original=large_catalog('a');
    auto bytes=save(original.get());
    expect(bytes.size()<codec::block,"small world under large catalog");
    auto copy=restore(original.get());
    Session replay(st_replay(copy.get(),0),st_close);
    expect(replay && save(replay.get())==bytes,"large catalog replay");
    return bytes;
}

static void catalog_identity() {
    checksum_blocks();
    auto bytes=large_catalog_save();
    auto changed=large_catalog('b');
    Session foreign(st_restore(changed.get(),bytes.data(),uint32_t(bytes.size())),st_close);
    expect(!foreign && Name(st_error())=="catalog mismatch","catalog tail mismatch");
}
