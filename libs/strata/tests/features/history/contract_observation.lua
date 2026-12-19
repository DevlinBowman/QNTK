-- A queue may care about category order, distinct categories or exact
-- multiplicity. Its count follows recorded samples and the declared reset.
local S=require("lua.standard")
local H,a=S.History,S.Author
local one=a.ref(1)
local items=a.get(one,"items")
local types=a.map_refs(items,"entry",a.get(a.var("entry"),"category"))
local function queue(mode)
    local key=H.key("Inventory",{parts={{[mode]=types}}})
    local visit=H.visits("Visits",{key=key,event="Sample",field="inventory",
        by="player",match=a.get(one,"active"),since=a.history("Reset")})
    local s=require("lua.strata").open(arg[1],S.Compose({
        history={mode="replay"},
        fields={{"items","list",0},{"active","ref",1},{"category","ref",1}},
        entities={{id=1},{id=2},{id=3,category=1},{id=4,category=1},{id=5,category=2},{id=6,category=2}},
        definitions={
            S.Fact("Sample","player:ref inventory:list"),S.Fact("Reset",""),
            S.Command("Restart","",{a.emit("Reset")}),
            S.Command("Change","player:ref x:ref y:ref z:ref",{
                a.emit("Sample",a.get(one,"active"),key()),
                a.set(one,"items",a.list(a.arg("x"),a.arg("y"),a.arg("z"))),a.set(one,"active",a.arg("player")),
            }),
        },
    },key,visit))
    local function change(player,values,expected)
        assert(s:submit(1,"Change",{player,values[1],values[2],values[3]}))
        for _,view in ipairs({s,s:restore(s:save()),s:replay()}) do
            assert(view:query(1,visit,{})==expected,mode.." expected "..expected)
        end
    end
    change(1,{3,4,5},1)
    change(1,{6,4,3},mode=="sequence" and 1 or 2)
    change(1,{3,5,6},mode=="set" and 3 or 1)
    change(2,{4,5,6},1)
    change(1,{4,6,5},mode=="set" and 4 or 2)
    assert(s:submit(1,"Restart",{}))
    assert(s:query(1,visit,{})==1)
end
queue("sequence")
queue("multiset")
queue("set")
