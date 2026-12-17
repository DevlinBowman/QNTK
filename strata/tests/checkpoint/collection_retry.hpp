// A failed promotion must leave the intern table and unpublished slots
// reusable. A restored slot may be expired while its neighbor is pending.
#pragma once
#include "fixture.hpp"
#include "session/storage/collections.hpp"

static void collection_retry() {
    Collections values;
    values.emplace_back();
    values.settle({});
    auto fork=values;
    for (int i:{1,2,1,3}) values.emplace_back(Args{i});
    bool refused=false;
    try { values.settle({true,true,true}); }
    catch (const std::out_of_range &) { refused=true; }
    expect(refused && values.distinct()==1 && values.settled()==1,"partial promotion rollback");
    expect(values.size()==5 && values[4]==Args{3},"scratch retained");
    values.settle({true,false,true,true});
    expect(values.distinct()==3 && values.settled()==5,"retry promotion");
    expect(values.slot(1)==values.slot(3) && values.slot(2)==-1,"shared value and expired handle");
    expect(values[1]==Args{1} && values[4]==Args{3},"retry payloads");
    expect(fork.size()==1 && fork[0].empty(),"untouched fork");
}

// Keep valid ordering and checksum while inserting a row the writer
// can never publish. Both restore paths must reject it before tracing slots.
static void invalid_publications() {
    auto session=fixture(true,true);
    restore(session.get());
    for (Name kind:{"decline","recall"}) {
        reject(session.get(),kind=="decline" ? "unexpected decline values" : "unexpected recall",
               [&](auto &w) {
            Draft extra{w.revision,1,1,kind,"Start",{},0,0,0,{1}};
            extra.serial=++w.watermark;
            w.journal.push_back(std::move(extra));
        });
    }
}

// Simulate a damaged journal row discovered after input publication.
static void retention_faults() {
    for (const auto *mode:{"replay","gameplay"}) {
        auto game=std::make_shared<Game>();
        game->history.mode=mode;
        game->history.published_only=true;
        game->entities.insert(1);
        World world(game);
        world.lists.emplace_back(Args{1});
        world.journal.push_back({1,0,1,"request","bad",{},0,0,0,{1}});
        bool rejected=false;
        try { world.retain_input({1,"Post",{}},0); }
        catch (const std::out_of_range &) { rejected=true; }
        expect(rejected && world.inputs.empty(),"failed publication leaked an input");
        world.journal.pop_back();
        expect(world.journal.empty(),"failed row retained");
        world.retain_input({1,"Post",{}},0);
        expect(world.inputs.size()==size_t(game->history.keeps_inputs()),"retry input retention");
    }
}

static void partial_collections() {
    Name invalid{1,0,1,0,0};
    codec::Reader bad{invalid.data(),invalid.size()};
    Collections corrupt;
    bool refused=false;
    try { codec::collections(bad,corrupt,true,true); }
    catch (const std::invalid_argument &e) { refused=Name(e.what())=="invalid collection slot"; }
    expect(refused,"retired empty handle");
    Name bytes{1,0,2,1,0,1,1,4};
    codec::Reader in{bytes.data(),bytes.size()};
    Collections lists;
    codec::collections(in,lists,true,true);
    expect(!in.left && lists.slot(1)==-1 && lists[2]==Args{2},"retired and pending slots");
    codec::Writer out{};
    codec::collections(out,lists,true,true);
    expect(out.data==bytes,"canonical slot encoding");
    for (int slot:{-2,1}) {
        bool rejected=false;
        try { lists.restore_slot(slot); }
        catch (const std::invalid_argument &) { rejected=true; }
        expect(rejected && lists.size()==3,"invalid restored slot accepted");
    }
}
