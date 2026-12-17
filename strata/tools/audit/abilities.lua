-- Exercise extensions written independently of their host operation. Observe order, authority and capture time.
local a=require("lua.author")
local D=require("lua.standard.definition")
local W=require("lua.standard.watch")
local x,y,z=a.ref(1),a.ref(2),a.ref(3)

local function ordering(open,report)
    local target=a.arg("target")
    local protect=D.rule("before","Protection","Apply",{a.guard(a.negate(a.eq(target,z)),"protected")})
    local redirect=D.rule("before","Redirect","Apply",{a.amend("target",z)})
    local function run(first,second)
        local s=open({entities={{id=1},{id=2},{id=3}},fields={{"marked","bool",false}},definitions={
            D.command("Apply","target:ref",{a.set(target,"marked",true)}),
        },rules={first,second}})
        local ok,why=s:submit(1,"Apply",{2})
        if not ok then return why end
        return s:get(3,"marked")==1 and "marked" or "unchanged"
    end
    report("A1","protect then redirect",run(protect,redirect),"redirect then protect",run(redirect,protect))
end

local function spend(open,report)
    local function condition() return a.eq(a.arg("value"),1) end
    local defs={
        D.command("Grant","",{}, "ref",a.invoke("Bind",1,x,y,1,0,1)),
        D.command("Apply","",{a.emit("Hit",y,1)}),
        D.procedure("Reward","holder:ref",{
            a.set(a.arg("holder"),"score",a.add(1,a.get(a.arg("holder"),"score"))),
            a.emit("Hit",y,1),
        }),
        D.command("Swap","item:ref",{a.invoke("TransferBinding",a.arg("item"),y)}),
        D.fact("Hit","who:ref value:int"),
    }
    local listener=W.listen("Next","Hit",1,a.arg("who"),function(_,holder)
        return {a.invoke("Reward",holder)}
    end,condition)
    local s=open(D.compose({entities={{id=1},{id=2}},fields={{"score","int",0}},
        definitions=defs,rules={listener}},W.library(1)))
    local id=assert(s:submit(1,"Grant",{}))
    assert(s:submit(1,"Swap",{id}))
    assert(s:submit(1,"Apply",{}))
    assert(s:get(2,"score")==1 and s:get(1,"score")==0 and s:save()==s:replay():save())
    report("A2","nested matching event, rewards to transferred holder",s:get(2,"score"))
end

local function capture(open,report)
    local target=a.arg("target")
    local enemy=a.invoke("Enemy",target)
    local defs={
        D.query("Enemy","target:ref","bool",a.both(a.get(target,"permanent"),
            a.negate(a.eq(a.get(target,"controlledBy"),a.controller())))),
        D.command("Declare","target:ref",{
            a.guard(enemy,"ally"),a.queue(a.controller(),"Resolve",target,enemy),
        }),
        D.command("Change","",{a.set(z,"controlledBy",x)}),
        D.command("Pass","",{a.resolve()}),
        D.procedure("Resolve","target:ref frozen:bool",{
            a.emit("Checked",a.arg("frozen"),enemy,a.controller(),a.actor()),
        }),
        D.fact("Checked","then:bool now:bool controller:ref initiator:ref"),
    }
    local s=open({entities={{id=1},{id=2},{id=3,permanent=true,controlledBy=2}},
        fields={{"permanent","bool",false},{"controlledBy","ref",1}},definitions=defs})
    assert(not s:submit(1,"Declare",{2}))
    assert(s:submit(1,"Declare",{3}) and s:submit(2,"Change",{}))
    s=s:restore(s:save())
    assert(s:submit(2,"Pass",{}))
    for i=1,s:size() do
        local row=s:entry(i)
        if row.kind=="fact" and row.name=="Checked" then
            assert(table.concat(row.args,",")=="1,0,1,2")
            return report("A3","enemy then/now, controller/initiator",table.concat(row.args,","))
        end
    end
    error("missing decision")
end

local function timing(open,report)
    local spec={entities={{id=1}},fields={{"count","int",0}},definitions={
        D.fact("Signal",""),
        D.command("Trigger","",{a.emit("Signal")}),
    }}
    local grow=D.rule("after","Grow","Signal",{a.set(x,"count",1)})
    local observe=D.rule("after","Observe","Signal",{
        a.emit("Seen",a.get(x,"count"),a.at(a.anchor(),x,"count")),
    })
    table.insert(spec.definitions,D.fact("Seen","live:int published:int"))
    local function values(left,right)
        spec.rules={left,right}
        local s=open(spec)
        assert(s:submit(1,"Trigger",{}))
        for i=1,s:size() do
            local row=s:entry(i)
            if row.name=="Seen" and row.kind=="fact" then return table.concat(row.args,",") end
        end
        error("missing observation")
    end
    report("A4","live,published with change first",values(grow,observe),"observer first",values(observe,grow))
end

local function consumed(open,report)
    local M=require("lua.standard.modifiers")
    local grant={kind=1,operation="include",consume=true,value=function() return y end}
    local spec=D.compose({entities={{id=1},{id=2}},definitions={
        D.command("Grant","",{},"ref",a.invoke("Bind",1,x,x,1,0,0)),
        M.procedure("Add","base:list","list",x,a.arg("base"),{grant}),
        D.command("Use","",{},"list",a.invoke("Add",a.list(y))),
        D.query("Active","","int",a.count(W.match(1,x,"candidate"))),
    }},W.library(1))
    local s=open(spec)
    assert(s:submit(1,"Grant",{}))
    local result=s:items(assert(s:submit(1,"Use",{})))
    report("A5","already present, resulting members",table.concat(result,","),"charges left",s:query(1,"Active",{}))
end

return function(open,report)
    ordering(open,report)
    spend(open,report)
    capture(open,report)
    timing(open,report)
    consumed(open,report)
end
