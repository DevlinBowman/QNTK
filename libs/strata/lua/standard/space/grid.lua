-- The table form owns material cells. The named form supplies coordinate queries without allocating cells.
local a=require("lua.author")
local D=require("lua.standard.definition")
local spatial=require("lua.standard.space.coordinates")

local function within(value,limit)
    return a.both(a.lt(0,value),a.negate(a.lt(limit,value)))
end

local function construct(name,spec)
    if type(name)=="table" then
        assert(spec==nil,"supply a single grid declaration")
        return require("lua.standard.space.board")(name)
    end
    local w,h=require("lua.standard.space.dimensions")(spec)
    local mode=spec.adjacency or "orthogonal"
    local x,y,u,v=a.arg("x"),a.arg("y"),a.arg("toX"),a.arg("toY")
    local function inside(i,j) return a.both(within(i,w),within(j,h)) end
    local point="x:int y:int"
    local pair=point.." toX:int toY:int"
    local cell=a.add(x,a.mul(w,a.sub(y,1)))
    local index=a.arg("cell")
    local valid=within(index,w*h)
    local row=a.div(a.sub(index,1),w)
    local distance=spatial.metric(a.abs(a.sub(x,u)),a.abs(a.sub(y,v)),mode)
    local function query(suffix,args,condition,value,default)
        return D.export(D.guarded_query(name.."."..suffix,args,"int",condition,value,default))
    end
    return {name=name,records={Grid={[name]={width=w,height=h,adjacency=mode}}},definitions={
        D.export(D.query(name..".inside",point,"bool",inside(x,y))),
        query("cell",point,inside(x,y),cell,0),
        query("x","cell:int",valid,a.sub(index,a.mul(w,row)),0),
        query("y","cell:int",valid,a.add(row,1),0),
        query("distance",pair,a.both(inside(x,y),inside(u,v)),distance,-1),
        D.export(D.query(name..".adjacent",pair,"bool",a.eq(a.invoke(name..".distance",x,y,u,v),1))),
    }}
end
return require("lua.authoring.arguments").call("S.Space.grid",construct)
