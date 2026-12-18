-- A batch swaps two readings against the same baseline. Group treatment
-- preserves input order even though the readings take different treatments.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local engine=require("lua.strata")
local root,x,y,z,w=a.ref(1),a.ref(2),a.ref(3),a.ref(4),a.ref(5)
local item=a.var("item")

local function clear(id)
    return {a.set(id,"reading",0),a.emit("Handled",id)}
end
local function library(limit)
    return S.Settlement.define("Balance",{
        scope=root,watch={"reading"},limit=limit,
        consequence=S.Consequence{
            when=function(id) return a.lt(0,a.get(id,"reading")) end,
            treatments={
                {name="High",where=function(id) return a.lt(5,a.get(id,"reading")) end,apply=clear},
                {name="Low",where=function() return true end,apply=clear},
            },
        },
    })
end

local function swap(balance)
    return balance.batch{
        subjects=a.list(x,y),
        commit={a.set(x,"reading",a.get(y,"reading")),a.set(y,"reading",a.get(x,"reading"))},
        apply=function(due,pools)
            return {
                a.guard(a.eq(pools.High,a.list(y)),"bad high pool"),
                a.guard(a.eq(pools.Low,a.list(x)),"bad low pool"),
                a.each(due,"item",{a.set(item,"reading",0)}),
            }
        end,
        publish=function(due) return {a.each(due,"item",{a.emit("Handled",item)})} end,
        cleanup=function() return {a.set(root,"clean",true)} end,
    }
end

local function nested(balance)
    return balance.batch{
        subjects=a.list(z),commit={a.set(z,"reading",7)},
        apply=function() return {a.set(z,"reading",0)} end,
        publish=function() return {a.emit("Handled",z)} end,
        cleanup=function() return {a.set(w,"reading",1)} end,
    }
end

local function scheduler(game)
    local T=S.Timing
    local profile=T.define{activation=T.Event,execution=T.Immediate,interruption=T.Exclusive,ordering=T.Stable}
    local listener={
        event="Handled",name="Observe",family="Sensor",subject=root,controller=function() return root end,
        members=function() return a.list(root) end,key=function() return 1 end,
        arguments=function() return {a.arg("who")} end,
    }
    local channel={profile=profile,fact="Captured",params="who:ref",listeners={listener},
        deliver=function(read) return {
            a.guard(a.negate(a.invoke("Balance.busy")),"busy during delivery"),a.emit("Delivered",read("who")),
        } end}
    return T.events("Dispatch",game,{scope=root,settlement="Balance",channels={channel}})
end

local function game(limit)
    local balance=library(limit)
    local book=D.compose({
        entities={{id=1},{id=2,reading=8},{id=3,reading=3},{id=4},{id=5}},
        fields={{"reading","int",0},{"clean","bool",false}},
        definitions={
            D.fact("Handled","who:ref"),D.fact("Delivered","who:ref"),
            D.query("Enabled","","bool",true),D.query("Protected","","bool",a.protected_choice()),
            D.command("Swap","",{a.emit("Handled",root),swap(balance)}),
            D.procedure("Nested","",{nested(balance)}),
        },
        routes={D.route("Sensor",1,"Enabled")},
        rules={D.rule("after","Follow","Handled",{
            a.when(a.eq(a.arg("who"),x),{
                a.guard(a.eq(a.group_size(a.anchor()),2),"split group"),
                a.guard(a.eq(a.get(y,"reading"),0),"partial transfer"),
                a.invoke("Nested"),
                a.guard(a.eq(a.prompt("proceed",root,0,1),1),"refused"),
            }),
        })},
    },balance)
    return D.compose(book,scheduler(book))
end

local function verify(s)
    assert(s:get(1,"clean")==1 and s:get(5,"reading")==0 and s:query(1,"Balance.busy",{})==0)
    assert(#s:events("Balance.joined")==1 and #s:events("Balance.settled")==1)
    local nested=S.Settlement.inspect(s,"Balance",s:events("Balance.joined")[1])
    local parent=S.Settlement.inspect(s,"Balance",s:events("Balance.settled")[1])
    assert(nested.joined and nested.waves[1][1].subjects[1]==4)
    assert(#parent.waves==2 and parent.waves[2][1].subjects[1]==5)
    assert(parent.waves[1][1].treatment=="High" and parent.waves[1][1].subjects[1]==3)
    assert(parent.waves[1][2].treatment=="Low" and parent.waves[1][2].subjects[1]==2)
    local delivered=s:events("Delivered")
    assert(#delivered==5 and #s:events("Dispatch")==2)
    assert(s:position(delivered[2])>s:position(parent.settled))
    for i,expected in ipairs({1,4,2,3,5}) do
        assert(s:entry(s:position(delivered[i])).args[1]==expected)
    end
    assert(s:save()==s:replay():save())
end

local s=engine.open(arg[1],game(2))
local before=s:save()
assert(s:probe(1,{{command="Swap"}})[1].status=="waiting" and s:save()==before)
assert(s:submit(1,"Swap",{}) and s:query(1,"Protected",{})==1)
assert(#s:events("Delivered")==1 and s:query(1,"Balance.busy",{})==1)
s=s:restore(s:save())
local paused=s:save()
assert(not s:answer(1,s:pending(1),0) and s:save()==paused)
assert(s:answer(1,s:pending(1),1))
verify(s)
local limited=engine.open(arg[1],game(1))
assert(limited:submit(1,"Swap",{}))
local checkpoint=limited:save()
local ok,why=limited:answer(1,limited:pending(1),1)
assert(not ok and why:find("stabilization budget exhausted",1,true) and checkpoint==limited:save())
