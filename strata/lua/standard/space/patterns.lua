-- Store reusable footprint definitions separately from their owners. A key
-- selects an indexed sequence of local right/forward offsets, including empty ones.
local a=require("lua.author")
local sequence=require("lua.sequence")
local pattern=require("lua.standard.space.pattern")
local Patterns={}

local function integer(value)
    return type(value)=="number" and value%1==0 and math.abs(value)<=2147483647
end

local function validate(points)
    local seen={}
    for _,point in ipairs(sequence(points,"pattern offsets")) do
        assert(#sequence(point,"right, forward")==2 and integer(point[1]) and integer(point[2]),
            "expected integer right, forward")
        local right,forward=point[1],point[2]
        local column=seen[right] or {}
        assert(not column[forward],"duplicate pattern offset")
        column[forward]=true
        seen[right]=column
    end
end

function Patterns:add(key,points)
    assert(not self.sealed,"pattern catalog already compiled")
    assert(key==self.count+1,"expected next pattern key")
    validate(points)
    for _,point in ipairs(points) do
        local row={[self.key]=key,[self.right]=point[1],[self.forward]=point[2]}
        self.allocate(row)
    end
    self.count=key
    self.records[tostring(key)]={size=#points}
    return key
end

function Patterns:known(key)
    self.sealed=true
    return a.between(key,1,self.count)
end

function Patterns:project(name,spec)
    local key=spec.pattern or a.arg("pattern")
    local projection={}
    for field,value in pairs(spec) do projection[field]=value end
    projection.points=a.lookup(self.key,key)
    projection.right,projection.forward=self.right,self.forward
    projection.active=self:known(key)
    if spec.active~=nil then projection.active=a.both(spec.active,projection.active) end
    projection.params=spec.params or "origin:ref pattern:int"
    projection.origin=spec.origin or a.arg("origin")
    local result=pattern.define(name,projection)
    result.records.Pattern[name].catalog=self.name
    return result
end

function Patterns:library()
    self.sealed=true
    return {
        fields={{self.key,"int",0},{self.forward,"int",0},{self.right,"int",0}},
        records={[self.name..".patterns"]=self.records},
    }
end

local function construct(name,storage)
    assert(type(name)=="string" and name:match("^[%a_][%w_]*$"),"invalid pattern catalog name")
    local allocate=storage
    if type(storage)=="table" then
        allocate=function(row)
            row.id=#storage+1
            storage[row.id]=row
        end
    end
    assert(type(allocate)=="function","expected an entity list or allocator")
    return setmetatable({name=name,count=0,allocate=allocate,records={},
        key=name.."_pattern",forward=name.."_forward",right=name.."_right"},{__index=Patterns})
end
return require("lua.authoring.arguments").call("S.Space.patterns",construct)
