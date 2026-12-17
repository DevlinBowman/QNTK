-- A field chooses an indexed footprint. The origin supplies position and
-- facing while a different source can supply the offsets for a printed action.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard.symbols")
local M={}

function M.contains(projection,origin,item,source)
    return projection.contains(origin,projection.offsets(source or origin),item)
end

local function projection(name,spec,offsets,result)
    local current=S.define("Query",name..".current",{result=result})
    local contains=S.define("Query",name..".contains",{returns="bool"})
    return S.executable("Pattern",name,{
        result=result,offsets=offsets,contains=contains,current=current,
        call=function(self,origin,source)
            return a.invoke(self,origin,offsets(source or origin))
        end,
        build=function(self,patterns)
            local raw=patterns:project(name,{zone=spec.zone,result=result,fx=spec.fx,fy=spec.fy})
            raw.records.Pattern[name].current=current.name
            local origin=a.arg("origin")
            local live=D.export(D.query(current,"origin:ref","list",self(origin)))
            return D.compose(raw,{definitions={live}})
        end,
    })
end

function M.define(name,spec)
    local zone,field=spec.zone,spec.field
    assert(S.is(zone,"Zone") and zone.cell,"expected grid zone")
    assert(S.is(field,"Field") and field.type=="int","expected integer pattern field")
    local offsets=S.define("Query",name,{returns="int",field=field})
    local members=projection(spec.members or "Within"..name,spec,offsets,zone.member)
    local cells=projection(spec.cells or zone.cells.name.."Within"..name,spec,offsets,zone.cell)
    return S.executable("Range",name,{
        zone=zone,field=field,offsets=offsets,members=members,cells=cells,fx=spec.fx,fy=spec.fy,
        call=function(_,source) return offsets(source) end,
        build=function(_,patterns)
            assert(patterns.name==name,"wrong offset catalog")
            local key=spec.parameter or "source"
            -- Zero is outside the catalog. Suppressing the current projection
            -- leaves the source's stored pattern intact for later reads.
            local source=a.arg(key)
            local value=a.get(source,field)
            local read
            if spec.enabled then
                read=D.export(D.guarded_query(offsets,key..":ref","int",spec.enabled(source),value,0))
            else
                read=D.export(D.query(offsets,key..":ref","int",value))
            end
            return D.compose({definitions={read}},patterns:library(),members:build(patterns),cells:build(patterns))
        end,
    })
end

return require("lua.authoring.arguments").exports("S.Space.",M)
