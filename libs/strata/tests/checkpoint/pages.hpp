// Fork at adjacent page boundaries, then change and truncate independent
// suffixes. Reading or encoding the control must preserve its shared prefix.
#pragma once
#include "fixture.hpp"

static void archive_pages() {
    for (int length : {63,64,65,127,128,129}) {
        Archive<Args> original;
        for (int i=0; i<length; ++i) original.push_back({i});
        const auto &control=original;
        expect(control.shared()==0,"unshared archive");
        auto edited=original;
        auto shorter=original;
        expect(control.shared()==control.size(),"shared prefix");
        edited.at(0).front()=-1;
        edited.back().front()=-2;
        shorter.pop_back();
        expect(shorter.size()==size_t(length-1),"short fork");
        shorter.emplace_back(1,-3);
        edited.push_back({length});
        expect(edited.shared()<edited.size(),"changed pages detached");
        Archive<Args> truncated;
        {
            auto source=original;
            source.back().front()=-9;
            truncated=source;
            truncated.pop_back();
        }
        truncated.push_back({-4});
        expect(truncated.size()==size_t(length) && truncated.back()==Args{-4},"sole surviving branch");
        expect(shorter.back().front()==-3 && edited.at(length-1).front()==-2,"independent tails");
        int next=0;
        control.encode([&](const Args &row){ expect(row==Args{next++},"archive order"); });
        expect(next==length && control.at(0).front()==0 && control.back().front()==length-1,"original rows");
    }
}
