-- Build physical instances from shared definitions before a match opens.
-- Reserve equal space per instance so hidden membership counts cannot shift later IDs.
local sequence=require("lua.sequence")
local Symbol=require("lua.symbol")
local Catalog={}

local function copy(fields)
    local row={}
    for key,value in pairs(fields) do row[key]=value end
    return row
end

local function dense(rows)
    for i,row in ipairs(sequence(rows,"initial entities")) do
        assert(row.id==i,"initial entities must have consecutive IDs")
    end
end

function Catalog:add(fields)
    assert(not self.sealed,"catalog already compiled")
    local entity=copy(fields or {})
    assert(entity.id==nil,"catalog owns entity IDs")
    entity.id=#self.entities+1
    self.entities[entity.id]=entity
    return entity.id
end

function Catalog:define(key,record,members)
    assert(not self.sealed,"catalog already compiled")
    assert(type(key)=="string" and key~="" and not self.models[key],"invalid or duplicate model "..tostring(key))
    local rows={}
    for i,fields in ipairs(sequence(members,"model members")) do
        assert(self.parent, "model members require a membership field")
        assert(fields.id==nil and fields[self.parent]==nil,"catalog owns membership identities")
        rows[i]=copy(fields)
    end
    self.count=self.count+1
    self.models[key]={index=self.count,record=record,members=rows}
    self.width=math.max(self.width,#rows)
    return self.count
end

-- A caller may bind an existing seat or create a new instance in the same sequence.
function Catalog:instance(key,id)
    assert(not self.sealed,"catalog already compiled")
    local model=assert(self.models[key],"unknown model "..tostring(key))
    if id==nil then id=self:add() end
    local entity=assert(self.entities[id],"unknown instance")
    assert(entity.id==id and not self.bound[id],"invalid or duplicate instance")
    self.bound[id]=true
    table.insert(self.instances,{entity=entity,model=model})
    return entity,model.record,model.index
end

-- Other setup libraries may append dense entities until this final step. Only
-- actual members occupy rows. The boundary also protects the first runtime create.
function Catalog:finish()
    assert(not self.sealed,"catalog already compiled")
    local rows=self.entities
    dense(rows)
    local base=#rows
    for _,binding in ipairs(self.instances) do
        assert(rows[binding.entity.id]==binding.entity,"instance changed during setup")
    end
    self.sealed=true
    if not self.parent then return rows end

    for _,binding in ipairs(self.instances) do
        for i,fields in ipairs(binding.model.members) do
            local member=copy(fields)
            member.id,member[self.parent]=base+i,binding.entity.id
            rows[#rows+1]=member
        end
        base=base+self.width
    end
    rows[#rows+1]={id=base+1}
    return rows
end

return function(spec)
    if Symbol.is(spec.memberOf,"Field") then
        assert(spec.memberOf.type=="ref","membership requires a reference field")
    end
    local parent
    if spec.memberOf ~= nil then
        parent = Symbol.name(spec.memberOf, "Field")
        assert(parent ~= "" and parent ~= "id", "expected a membership field")
    end
    local entities=spec.entities or {}
    dense(entities)
    return setmetatable({entities=entities,parent=parent,models={},instances={},bound={},count=0,width=0},
        {__index=Catalog})
end
