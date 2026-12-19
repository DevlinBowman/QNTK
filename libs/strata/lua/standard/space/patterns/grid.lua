-- Compile a family's named patterns against a pair of Strata entities.
-- The caller supplies coordinate fields, orientation and line blockers.
local a = require("lua.author")
local Symbols = require("lua.standard.symbols")
local sequence = require("lua.sequence")
local P = require("lua.standard.authoring.parameter")
local footprint = require("lua.standard.space.patterns.footprint")
local bounds = require("lua.standard.space.patterns.bounds")
local Grid = {}
Grid.__index = Grid

local function fields(spec,known)
    for key in pairs(spec) do assert(known[key],"unknown grid field "..tostring(key)) end
end

local function line(self,axis,coordinate)
    local from,to = self.source,self.target
    local start,finish = a.get(from,coordinate),a.get(to,coordinate)
    local middle = a.var("middle")
    local value = a.get(middle,coordinate)
    local between = a.both(a.lt(a.min(start,finish),value),a.lt(value,a.max(start,finish)))
    local blocked = a.any(a.lookup(axis,a.get(from,axis)), "middle",
        a.both(between,self.blocked(middle)))
    return a.and_then(a.eq(a.get(from,axis),a.get(to,axis)),a.negate(blocked))
end

local function either(tests,first,last)
    if first>last then return false end
    if first==last then return tests[first] end
    local mid = math.floor((first+last-1)/2)
    return a.either(either(tests,first,mid),either(tests,mid+1,last))
end

-- Declare and register a union of clear lines in definition order.
-- Each pair names the shared axis and the coordinate along that axis.
function Grid:lines(name,axes)
    assert(type(self.blocked)=="function","line patterns require a blocker test")
    assert(#sequence(axes,"axes")>0,"expected at least one axis")
    for _,pair in ipairs(axes) do
        assert(#sequence(pair,"axis fields")==2,"expected an axis and a coordinate")
    end
    local pattern = Symbols.define("Pattern",name,{axes=axes})
    self.registered[pattern] = true
    self.order[#self.order+1] = pattern
    return pattern
end

local function lines(grid,pattern)
    local tests = {}
    for i,pair in ipairs(pattern.axes) do tests[i] = line(grid,pair[1],pair[2]) end
    local test = either(tests,1,#tests)
    return bounds.mark(grid,test,{pattern=pattern})
end

local function identity(n) return n end

-- Use the same grid limits, deltas and orientation for a single move as
-- for an attack pattern. A zero displacement cannot change squares.
local function displacement(self,pair)
    local x,y = require("lua.standard.space.patterns.offsets").pair(pair,"offset")
    assert(x~=0 or y~=0,"offset cannot be stationary")
    assert(math.abs(x)<self.width and math.abs(y)<self.height,"offset outside the grid")
    return x,y
end

function Grid:offset(pair,orient)
    local points
    if Symbols.is(pair,"Pattern") then
        points = self.offsets(pair,"offset").offsets
    else
        displacement(self,pair)
        points = {pair}
    end
    return footprint(self,points,orient or identity)
end

-- Visit only lattice points strictly inside a declared displacement.
-- Reduce the vector once so long paths need no temporary list.
function Grid:between(pair)
    local x,y = displacement(self,pair)
    local n,r = math.abs(x),math.abs(y)
    while r~=0 do n,r = r,n%r end
    local dx,dy = x/n,y/n
    local i = 0
    return function()
        i = i+1
        if i<n then return i*dx,i*dy end
    end
end

function Grid:match(spec)
    fields(spec,{items=true,selector=true,field=true,halfTurn=true})
    assert(spec.halfTurn==nil or type(spec.halfTurn)=="function","expected a half turn function")
    -- A field selector may itself locate the subject through a query.
    -- Bind that reference once across the alternatives for this match.
    local selector = spec.selector
    local subject = type(selector)=="table" and selector.op=="get" and selector.inputs[1]
    if type(subject)~="table" or subject.op~="nth" then subject=nil end
    if subject then selector = a.get(a.var("grid.subject"),selector.name) end
    local tests = {}
    local index = {}
    for _,pattern in ipairs(self.order) do index[pattern] = {} end
    for code,item in ipairs(sequence(spec.items,"grid definitions")) do
        local function orient(amount)
            return spec.halfTurn(amount,item)
        end
        local matches = a.eq(selector,code)
        for _,pattern in ipairs(sequence(item[spec.field],spec.field)) do
            local users = index[pattern]
            if users then
                users[#users+1] = matches
            else
                local points = self.offsets(pattern,spec.field).offsets
                local test = footprint(self,points,spec.halfTurn and orient or identity)
                tests[#tests+1] = a.and_then(matches,test)
            end
        end
    end
    for _,pattern in ipairs(self.order) do
        local users = index[pattern]
        if #users>0 then
            tests[#tests+1] = a.and_then(either(users,1,#users),lines(self,pattern))
        end
    end
    local test = either(tests,1,#tests)
    if not subject or test==false then return test end
    local match = a.any(a.list(subject),"grid.subject",test)
    return bounds.mark(self,match,{selector=spec.selector,localValue=selector,test=test})
end

local args = require("lua.authoring.arguments")
args.exports("grid:",Grid,true)
return args.call("S.Space.matchGrid",function(spec)
    fields(spec,{source=true,target=true,x=true,y=true,width=true,height=true,blocked=true,definitions=true})
    local function delta(field)
        return a.sub(a.get(spec.target,field),a.get(spec.source,field))
    end
    local size = P.integer(1,2147483647)
    local width,height = size(spec.width,"width"),size(spec.height,"height")
    local offsets = P.pattern(width,height)
    local registered = {}
    local check = P.many(function(item,path)
        if registered[item] then return item end
        return offsets(item,path)
    end)
    local function patterns(value,path)
        if Symbols.is(value) then value = {value} end
        return check(value,path)
    end
    local grid = setmetatable({
        source=spec.source,target=spec.target,blocked=spec.blocked,
        width=width,height=height,dx=delta(spec.x),dy=delta(spec.y),
        offsets=offsets,patterns=patterns,registered=registered,order={},
    },Grid)
    if spec.definitions~=nil then require("lua.standard.space.patterns.square")(grid,spec) end
    return grid
end)
