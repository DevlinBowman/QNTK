-- Relate cells and occupants through the same grid. Stored coordinates
-- are only meaningful while their subject has an address on this board.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.symbol")
local neighbors=require("lua.standard.space.neighbors")
local M={}

function M.declare(zone,name,spec)
    local function query(key,returns,params)
        return S.define("Query",name.."."..key,{returns=returns,params=params})
    end
    local pair="first:ref second:ref"
    zone.located=query("located","bool","item:ref")
    local offsets="origin:ref dx:int dy:int"
    zone.offsetCells=query("offsetCells","list",offsets)
    zone.offsetMembers=query("offsetMembers","list",offsets)
    zone.distance=query("distance","int",pair)
    zone.adjacent=query("adjacent","bool",pair)
    zone.same=query("same","bool",pair)
    zone.neighbors=S.define("Query",spec.neighbors or name..".neighbors",{
        anchor=zone.cell,result=zone.cell,returns="list",params="spot:ref",
    })
end

-- Reject an absent origin before arithmetic. Bounds on the displacement
-- keep even an extreme offset from overflowing a coordinate.
local function offset(zone,shape,op,lookup)
    local origin,dx,dy=a.arg("origin"),a.arg("dx"),a.arg("dy")
    local x,y=a.get(origin,zone.x),a.get(origin,zone.y)
    local function inside(n,delta,limit)
        return a.between(delta,a.sub(1,n),a.sub(limit,n))
    end
    local valid=a.both(inside(x,dx,shape.width),inside(y,dy,shape.height))
    local result=lookup(a.add(x,dx),a.add(y,dy))
    return {kind="query",name=op.name,declaration=op,params=op.params,result="list",body={
        a.let("items",a.empty()),
        a.when(zone.located(origin),{a.when(valid,{a.assign("items",result)})}),
        a.finish(a.var("items")),
    }}
end

function M.install(zone,defs,record,shape)
    local item,first,second=a.arg("item"),a.arg("first"),a.arg("second")
    local function position(subject) return a.get(subject,zone.x),a.get(subject,zone.y) end
    local x,y=position(first)
    local present=a.either(zone.cell(item),zone.member(item))
    local valid=a.both(zone.located(first),zone.located(second))
    local distance=a.invoke(zone.grid.name..".distance",x,y,position(second))
    local measured=zone.distance(first,second)
    local function add(key,expression)
        local op=zone[key]
        record[key]=op.name
        defs[#defs+1]=D.query(op,op.params,op.returns,expression)
    end
    add("located",a.both(present,zone.grid.inside(position(item))))
    record.offsetCells,record.offsetMembers=zone.offsetCells.name,zone.offsetMembers.name
    defs[#defs+1]=offset(zone,shape,zone.offsetCells,zone.cellsAt)
    defs[#defs+1]=offset(zone,shape,zone.offsetMembers,zone.at)
    record.distance=zone.distance.name
    defs[#defs+1]=D.guarded_query(zone.distance,zone.distance.params,"int",valid,distance,-1)
    add("adjacent",a.eq(measured,1))
    add("same",a.eq(measured,0))
    add("neighbors",neighbors(zone,a.arg("spot")))
end
return M
