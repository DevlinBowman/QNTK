-- Check a rotating footprint against explicit compass vectors. Compare
-- reachable cells with a flood fill over every blocker layout on nine squares.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local defs=S.Definitions()
local map=defs:gridZone("Map",{cell="Square",member="Piece",x="col",y="row",field="inside",
    blocks=function(item) return a.get(item,"solid") end})
local size={width=3,height=3}
local entities={{id=1,col=1,row=1,inside=true}}
local function parcel(x,y,inside)
    local id=#entities+1
    entities[id]={id=id,col=x,row=y,inside=inside,parcel=true}
end
for y=1,3 do for x=1,3 do parcel(x,y,true) end end
parcel(2,2,true)
parcel(0,2,false)
parcel(4,2,false)
local firstCell=#entities+1
S.Zone.populate(map,entities,size)
local patterns=S.Space.patterns("Mask",entities)
patterns:add(1,{{1,0},{0,1},{-1,0},{0,-1},{0,0}})
local limit=2147483647
patterns:add(2,{{0,limit},{limit,0},{0,0},{-limit,0},{0,-limit},{1,0}})
local function scan(name,order)
    return patterns:project(name,{grid="Bounds",order=order,x="col",y="row",
        active=a.get(a.arg("origin"),"inside"),where=function(item) return a.get(item,"parcel") end})
end
local fields={{"solid","bool",false},{"parcel","bool",false},{"fx","int",0},{"fy","int",1}}
local commands={
    D.command("Look","x:int y:int fx:int fy:int",{
        a.set(a.actor(),"col",a.arg("x")),a.set(a.actor(),"row",a.arg("y")),
        a.set(a.actor(),"fx",a.arg("fx")),a.set(a.actor(),"fy",a.arg("fy")),
    }),
    D.command("Leave","",{a.set(a.actor(),"inside",false)}),
    D.command("Block","who:ref",{a.set(a.arg("who"),"solid",true)}),
}
local book=S.compose({entities=entities,fields=fields,definitions=commands},
    defs:library(),map:build(size),S.Space.grid("Bounds",size),patterns:library(),
    scan("Sweep","offset"),scan("Sorted","identity"),S.Space.traversal("Paths",{zone=map}))
local base=require("lua.strata").open(arg[1],book)
local compass={{1,0},{0,1},{-1,0},{0,-1}}
local function cell(x,y)
    if x>=1 and y>=1 and x<=3 and y<=3 then return (y-1)*3+x end
end

local function footprint(x,y,facing)
    local expected,seen={},{}
    local function add(id)
        expected[#expected+1]=id
        seen[id]=true
    end
    local function include(square)
        if square then add(square+1) end
        if square==5 then add(11) end
    end
    for step=-1,2 do
        local vector=compass[(facing-1+step)%4+1]
        include(cell(x+vector[1],y+vector[2]))
    end
    include(cell(x,y))
    return expected,seen
end

local function check(s,x,y,facing)
    local dx,dy=unpack(compass[facing])
    local args={x,y,dx,dy}
    assert(s:submit(1,"Look",args))
    local expected,seen=footprint(x,y,facing)
    local before=s:save()
    C.list("footprint order",s:query_items(1,"Sweep",{1,1}),expected,args)
    table.sort(expected)
    C.list("identity order",s:query_items(1,"Sorted",{1,1}),expected,args)
    for id=1,firstCell do
        C.equal("footprint membership",s:query(1,"Sweep.contains",{1,1,id}),seen[id] and 1 or 0,args)
    end
    C.unchanged("spatial queries",s,before)
    local off=s:fork()
    assert(off:submit(1,"Leave",{}))
    C.list("absent origin",off:query_items(1,"Sweep",{1,1}),{})
    C.equal("absent membership",off:query(1,"Sweep.contains",{1,1,expected[1]}),0)
end

-- Every extreme offset misses. Preserve the center and the valid offset
-- to the right, even when an earlier point exceeds the coordinate range.
local function extremes(s)
    local right={3,7,9,5}
    for facing,vector in ipairs(compass) do
        assert(s:submit(1,"Look",{2,2,vector[1],vector[2]}))
        local expected={6,11,right[facing]}
        local before=s:save()
        local ok,ids=pcall(s.query_items,s,1,"Sweep",{1,2})
        C.equal("extreme clipping",ok,true)
        C.list("surviving offsets",ids,expected)
        for id=2,13 do
            local hit=id==6 or id==11 or id==right[facing]
            C.equal("clipped membership",s:query(1,"Sweep.contains",{1,2,id}),hit and 1 or 0)
        end
        C.unchanged("clipped query",s,before)
    end
end

-- No material cells are needed to distinguish the last legal coordinate
-- from its immediate neighbor on a maximum-width grid.
local function edge()
    local pieces={{id=1,x=1,y=1,fx=1},{id=2,x=limit,y=1,fx=-1}}
    local masks=S.Space.patterns("Edge",pieces)
    masks:add(1,{{0,limit},{0,limit-1}})
    local game=S.compose({
        entities=pieces,fields={{"x","int",0},{"y","int",0},{"fx","int",0},{"fy","int",0}},
    },S.Space.grid("Line",{width=limit,height=1}),masks:library(),masks:project("End",{grid="Line"}))
    local session=require("lua.strata").open(arg[1],game)
    local before=session:save()
    for origin=1,2 do
        C.list("last valid point",session:query_items(1,"End",{origin,1}),{3-origin})
        C.equal("last valid member",session:query(1,"End.contains",{origin,1,3-origin}),1)
    end
    C.unchanged("edge projection",session,before)
end

local function reachable(blocked,limit)
    local seen,frontier,result={[1]=true},{1},{}
    for step=1,math.min(9,limit) do
        local nextLayer={}
        for _,from in ipairs(frontier) do
            for to=1,9 do
                local dx=math.abs((from-1)%3-(to-1)%3)
                local dy=math.abs(math.floor((from-1)/3)-math.floor((to-1)/3))
                if dx+dy==1 and not blocked[to] and not seen[to] then
                    seen[to]=true
                    result[#result+1]=firstCell+to-1
                    nextLayer[#nextLayer+1]=to
                end
            end
        end
        frontier=nextLayer
    end
    table.sort(result)
    return result
end

local function routes(mask)
    local blocked,s={},base:fork()
    for index=1,9 do
        if math.floor(mask/2^(index-1))%2==1 then
            blocked[index]=true
            assert(s:submit(1,"Block",{index+1}))
        end
    end
    local before=s:save()
    for _,limit in ipairs({0,1,2,3,4,2147483647}) do
        local ids=s:query_items(1,"Paths",{1,limit})
        table.sort(ids)
        C.list("reachable cells",ids,reachable(blocked,limit),{mask,limit})
    end
    C.unchanged("path queries",s,before)
    if mask%73==0 then C.recover(s) end
end

local s=base:fork()
for x=1,3 do for y=1,3 do for i=1,4 do check(s,x,y,i) end end end
extremes(s)
edge()
C.recover(s)
for mask=0,511 do routes(mask) end
