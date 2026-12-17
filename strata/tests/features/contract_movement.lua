-- Custom movement shares its gate with discovery. Historical destinations
-- follow the committed batch even when a placement also ends membership.
local a=require("lua.author")
local S=require("lua.standard")
local R=require("lua.standard.rulebook")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local defs=S.Definitions()
local map=defs:gridZone("Grid",{cell="Tile",member="Unit",x="x",y="y",field="inside"})
local size={width=3,height=1}
local entities={{id=1,x=1,y=1,inside=true},{id=2,x=2,y=1,inside=true},{id=3}}
S.Zone.populate(map,entities,size)
local M=S.Space.movement
local unit=a.arg("unit")
local gate=S.Symbols.define("Permission","Passage")
local passage=R.extend(R.permission(gate,M.params),gate,{
    East={priority=1,where=a.eq(a.arg("dx"),1)},
})
local jump=M.move(map,"Jump",{permission=gate,absent="missing mover",blocked="east only"})
local place=M.place(map,"Place",{absent="missing cargo",invalid="invalid port",extra="leave:bool",
    write={a.set(unit,map.field,a.negate(a.arg("leave")))}})
local swap=M.exchange(map,"Swap",{absent="missing partner",duplicate="same partner"})
local pool=a.list(a.ref(6),a.ref(2),a.ref(4),a.ref(5))
local book=S.compose({entities=entities,definitions={
    D.query("Destinations","unit:ref","list",jump.destinations(unit,pool)),
    D.command("Move",M.params,{a.invoke("Jump",unit,a.arg("dx"),a.arg("dy"))}),
    D.command("Dock","unit:ref tile:ref leave:bool",{a.invoke("Place",unit,a.arg("tile"),a.arg("leave"))}),
    D.command("Trade","unit:ref other:ref",{a.invoke("Swap",unit,a.arg("other"))}),
    D.fact("Unrelated",""),D.command("Signal","",{a.emit("Unrelated")}),
}},defs:library(),map:build(size),passage,jump,place,swap)
local base=require("lua.strata").open(arg[1],book)
local function discovery()
    for id=1,3 do
        local expected=id==3 and {} or {id+4}
        C.list("east tiles",base:query_items(1,"Destinations",{id}),expected)
        for dx=-2,3 do
            local s=base:fork()
            local accepted=id<3 and dx==1
            local before=s:save()
            C.equal("gate",s:query(1,"Jump.allowed",{id,dx,0}),accepted and 1 or 0)
            C.equal("displacement",s:submit(1,"Move",{id,dx,0})~=nil,accepted)
            if accepted then
                local row=M.inspect(C.recover(s),map,s:events(map.moved)[1])
                C.list("east movement",{row.unit,row.fromX,row.toX},{id,id,id+1})
            else C.unchanged("failed movement",s,before) end
        end
    end
end
local function departures()
    local s=base:fork()
    C.command(s,1,"Trade",{1,2})
    local swaps=s:events(map.departed)
    C.equal("pair published",#swaps,2)
    C.command(s,1,"Dock",{1,5,0})
    C.equal("stationary",#s:events(map.departed),2)
    C.command(s,1,"Dock",{1,6,1})
    s=C.recover(s)
    local first=M.inspect(s,map,swaps[1])
    local second=M.inspect(s,map,swaps[2])
    C.equal("historical swap",first.toX,2)
    C.list("swap coordinates",{first.unit,first.fromX,first.toX,second.unit,second.fromX,second.toX},{1,1,2,2,2,1})
    C.equal("shared cause",first.action,second.action)
    local exit=M.inspect(s,map,s:events(map.departed)[3])
    C.equal("departure source",exit.fromX,2)
    C.equal("no destination",exit.toX,nil)
    C.equal("no row",exit.toY,nil)
    C.command(s,1,"Signal",{})
    for _,id in ipairs({s:events("Unrelated")[1],s:event(1)}) do
        local ok,why=pcall(M.inspect,s,map,id)
        C.equal("reject unrelated evidence",ok,false)
        assert(why:find("expected a grid transition",1,true))
    end
end
discovery()
departures()
for _,case in ipairs({
    {"Move",{3,1,0},"missing mover"},{"Move",{1,2,0},"east only"},
    {"Trade",{1,1},"same partner"},{"Trade",{1,3},"missing partner"},
    {"Dock",{1,2,0},"invalid port"},{"Dock",{3,5,0},"missing cargo"},
}) do C.command(base,1,case[1],case[2],case[3]) end
