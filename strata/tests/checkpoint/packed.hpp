// Verify legacy migration and both packed transfer paths, including checksummed malformed dictionary references.
#pragma once
#include "fixture.hpp"
#include "session/layout.hpp"

namespace packed_test {
template<class Read>
static void rejects(const Name &bytes,const char *message,Read read) {
    codec::Reader in{bytes.data(),bytes.size()};
    try { read(in); }
    catch (const std::invalid_argument &e) {
        expect(Name(e.what())==message,message);
        return;
    }
    expect(false,message);
}

static void numbers() {
    for (uint64_t value : {uint64_t(0),uint64_t(127),uint64_t(128),uint64_t(1)<<63,UINT64_MAX}) {
        codec::Writer out{};
        codec::put(out,value);
        codec::Reader in{out.data.data(),out.data.size()};
        expect(codec::get(in)==value && !in.left,"unsigned boundary");
    }
    codec::Writer out{};
    Args limits{INT32_MIN,-65,-64,-1,0,1,63,64,INT32_MAX};
    codec::arguments(out,limits);
    codec::Reader in{out.data.data(),out.data.size()};
    expect(codec::arguments(in)==limits && !in.left,"signed boundary");
    auto integer=[](auto &r){ codec::get(r); };
    rejects(Name(1,char(128)),"incomplete checkpoint",integer);
    rejects(Name({char(128),0}),"noncanonical packed integer",integer);
    rejects(Name(9,char(255))+char(2),"oversized packed integer",integer);
    rejects(Name(9,char(128))+char(128),"oversized packed integer",integer);
    rejects(Name(4,char(128))+char(16),"invalid packed number",[](auto &r){ codec::number(r); });
    rejects(Name(1,2),"invalid packed sequence",[](auto &r){ codec::arguments(r); });
    rejects(Name(1,1),"invalid journal label",[](auto &r){ codec::Decoder{r}.label(); });
}

}

static Name checked(codec::Writer &io) {
    auto digest=codec::digest(io.data.data(),io.data.size());
    io.integer(digest);
    return io.data;
}

static void packed_limits() {
    for (auto n:{uint64_t(127),uint64_t(128),uint64_t(1)<<63,UINT64_MAX}) {
        codec::Writer out;
        codec::put(out,n);
        codec::Reader in{out.data.data(),out.data.size()};
        expect(codec::get(in)==n && !in.left,"wide unsigned value");
    }
    for (size_t n:{size_t(1),size_t(INT32_MAX)+1}) {
        codec::Writer out;
        out.integer(n);
        // Only the length is supplied. An invalid count must fail before any row read.
        std::string_view input(out.data);
        codec::Reader in{nullptr,n==1 ? 8 : 8+12*n,read_checkpoint,&input};
        in.data=out.data.data();
        in.available=8;
        Journal rows;
        bool rejected=false;
        try { codec::journal(in,rows,true); }
        catch (const std::invalid_argument &e) { rejected=Name(e.what())=="invalid journal length"; }
        expect(rejected && rows.empty(),"invalid journal size accepted");
    }
}

static void reject_collection_tables(const Session &s,const Name &bytes) {
    // Locate the collection table through the base checkpoint layout.
    codec::Reader reader{bytes.data()+16,bytes.size()-24};
    uint64_t value;
    for (int i=0;i<4;++i) reader.integer(value);
    std::map<Position,Number> reservations;
    Values state;
    Args live;
    codec::dictionary(reader,reservations);
    codec::dictionary(reader,state);
    codec::sequence(reader,live);
    auto prefix=bytes.substr(0,reader.data-bytes.data());
    auto reject_table=[&](Name suffix,const char *reason) {
        codec::Writer io{prefix+suffix};
        reject_bytes(s.get(),checked(io),reason);
    };
    codec::Writer wide;
    codec::put(wide,uint64_t(INT32_MAX)+1);
    reject_table(wide.data,"invalid collection table");
    reject_table(Name({1,0})+wide.data,"invalid lists");
    reject_table({2,0},"invalid collection table");
    reject_table({1,2},"invalid packed sequence");
    codec::Writer large;
    codec::put(large,65537);
    reject_table(Name(1,1)+large.data+Name(65537,0),"invalid packed sequence");
    reject_table({2,0,1,2,2,0,1,0},"invalid collection slot");
    reject_table({0},"invalid collection table");
    reject_table({1,1,2},"invalid empty collection");
    reject_table({1,0,2,1},"invalid lists");
    reject_table({2,0,1,2,2,1,1,0},"unused collection value");
    reject_table({1,0,1,1,2},"invalid pending collections");
    reject_table({1,0,1,2},"invalid collection slot");
    reject_table({1,0,1,0},"invalid collection slot");
    reject_table({2,0,0},"duplicate collection value");
    reject_table({char(128),0},"noncanonical packed integer");
    reject_table(Name(10,char(255)),"oversized packed integer");
}

static void packed_checkpoints() {
    auto s=fixture(true);
    auto bytes=save(s.get());
    expect(bytes.substr(0,8)=="STRATA06","packed version");
    restore(s.get());
    codec::Writer old;
    old.bytes("STRATA05",8);
    old.integer(s->value.game->digest);
    checkpoint(old,s->value,false);
    auto previous=checked(old);
    Session migrated(st_restore(s.get(),previous.data(),previous.size()),st_close);
    expect(migrated && save(migrated.get())==bytes,"legacy load");
    packed_test::numbers();

    reject_collection_tables(s,bytes);
    auto invalid=bytes;
    invalid[7]='9';
    reject_bytes(s.get(),invalid,"unsupported checkpoint version");
    auto pending=restore(s.get());
    pending->value.lists.emplace_back(Args{1});
    reject_bytes(s.get(),save(pending.get()),"unsettled collections");
    expect(save(s.get())==bytes,"preserve original");
}
