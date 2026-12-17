-- Exercise allocation, promotion and field indexing through public play. Resume across both the body and after-rule.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local one,two=a.ref(1),a.ref(2)
local function book(policy)
    return {history=policy,entities={{id=1},{id=2}},
        fields={{"hand","list",0},{"other","list",0},{"score","int",0},{"cold","int",0},{"host","int",0}},
        definitions={
            D.command("Build","",{
                a.times(10,{a.discard(a.list(two))}),
                a.set(one,"hand",a.list(two,one)),
                a.emit("Mark"),
                a.set(one,"other",a.list(two,one)),
                a.set(one,"score",0),
                a.batch({a.set(one,"score",9),a.set(one,"cold",7),a.set(one,"host",3)}),
            }),
            D.fact("Mark",""),
            D.query("Prior","","int",a.last_at("Mark",one,"score")),
            D.query("Hand","e:event","list",a.at(a.arg("e"),one,"hand")),
            D.query("Difference","","list",a.changed("other",a.opening())),
            D.command("Wait","",{
                a.set(one,"hand",a.list(one,two)),
                a.let("saved",a.list(two,two)),
                a.discard(a.prompt("continue",one,0,1)),
                a.discard(a.enqueue(one,"Job",a.var("saved"))),
            }),
            D.procedure("Job","items:list",{a.set(one,"other",a.arg("items"))}),
            D.command("Run","",{a.resolve()}),
            D.command("Fail","",{a.set(one,"hand",a.list(two)),a.guard(false,"abort")}),
        },
        rules={D.rule("after","Confirm","Wait",{a.discard(a.prompt("confirm",one,0,1))})},
    }
end

local function verify(s,deltas)
    local stats=s:storage()
    assert(stats.handles==14 and stats.distinct==1 and stats.expired==12 and stats.pending==0)
    assert(stats.writes==6 and stats.deltas==deltas and stats.changes==1)
    local first,second=s:get(1,"hand"),s:get(1,"other")
    assert(first~=second and table.concat(s:items(first))=="21" and table.concat(s:items(second))=="21")
    local ok,why=pcall(s.items,s,10)
    assert(not ok and why:find("expired collection handle",1,true))
    local mark=s:events("Mark")[1]
    assert(s:query(1,"Prior",{})==0 and table.concat(s:query_items(1,"Hand",{mark}))=="21")
    assert(s:get(1,"other",s:position(mark))==0)
    for i=1,s:size() do
        if s:entry(i).kind=="batch" then
            for _,key in ipairs({"cold","host","score"}) do
                assert(s:get(1,key,i-1)==0 and s:get(1,key,i)==s:get(1,key))
            end
            return
        end
    end
    error("no batch")
end

local function resume(s)
    local before=s:save()
    assert(not s:submit(1,"Fail",{}) and s:save()==before)
    assert(s:submit(1,"Wait",{}) and s:storage().pending>0)
    local held=s:get(1,"hand")
    local child=s:fork()
    assert(child:answer(1,child:pending(1),1))
    local next=child:restore(child:save())
    assert(next:answer(1,next:pending(1),1) and next:storage().pending==0)
    assert(table.concat(next:items(held))=="12")
    assert(next:submit(1,"Run",{}) and table.concat(next:items(next:get(1,"other")))=="22")
    assert(not pcall(next.items,next,10))
    assert(s:pending(1) and child:pending(1) and not next:pending(1))
    return next
end

for _,mode in ipairs({"replay","gameplay"}) do
    local s=S.open(arg[1],book({mode=mode,fields={"host"}}))
    assert(s:field_retention("score").deltas and s:field_retention("hand").deltas)
    assert(s:field_retention("host").deltas and not s:field_retention("cold").deltas)
    assert(s:field_retention("other").changes and not s:field_retention("other").deltas)
    assert(s:submit(1,"Build",{}))
    verify(s,3)
    local bytes=s:save()
    assert(bytes:sub(1,8)=="STRATA06")
    local endgame=resume(s:restore(bytes))
    -- Historical reads populated cold and other exactly once on this branch.
    verify(s,5)
    assert(s:storage().deltas==5 and s:save()==bytes)
    if mode=="replay" then assert(endgame:save()==endgame:replay():save()) end
end
for _,mode in ipairs({"inspection","replay"}) do
    local s=S.open(arg[1],book({mode=mode,collections="all"}))
    assert(s:submit(1,"Build",{}) and s:storage().expired==0 and s:storage().distinct==2)
    assert(s:items(10)[1]==2)
    assert(s:save()==s:restore(s:save()):save())
end
for _,policy in ipairs({
    {mode="inspection",collections="published"}, {mode="replay",fields={"missing"}},
    {mode="replay",fields={"score","score"}}, {mode="gameplay",collections="unknown"},
}) do
    assert(not S.check(arg[1],book(policy)))
end
