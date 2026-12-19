-- Compile validated signed offsets on a bounded integer grid. Shorter
-- expressions are equivalent only for complete sets under a half turn.
local a = require("lua.author")
local bounds = require("lua.standard.space.patterns.bounds")

local function all(points,test)
    for _,p in ipairs(points) do
        if not test(p[1],p[2]) then return false end
    end
    return true
end

local function shell(points,radius)
    return #points==8*radius and all(points,function(x,y)
        return math.max(math.abs(x),math.abs(y))==radius
    end)
end

-- Every positive factor pair has four sign combinations. Count only
-- factors inside this grid and avoid multiplying unbounded coordinates.
local function product(points,value,width,height)
    if value==0 or #points%4~=0 or (width-1)*(height-1)>2147483647 then return false end
    if not all(points,function(x,y) return math.abs(x*y)==value end) then return false end
    local count = 0
    for x=1,math.floor(math.sqrt(value)) do
        if value%x==0 then
            local y = value/x
            if x<width and y<height then count = count+4 end
            if x~=y and y<width and x<height then count = count+4 end
        end
    end
    return count==#points
end

return function(grid,points,orient)
    local dx,dy = grid.dx,grid.dy
    local function mark(test,locations)
        return bounds.mark(grid,test,{points=locations})
    end
    if #points==0 then return false end
    local x,y = points[1][1],points[1][2]
    local radius = math.max(math.abs(x),math.abs(y))
    local value = math.abs(x*y)
    if product(points,value,grid.width,grid.height) then
        return mark(a.eq(a.mul(a.abs(dx),a.abs(dy)),value),points)
    end
    if shell(points,radius) then
        return mark(a.eq(a.max(a.abs(dx),a.abs(dy)),radius),points)
    end
    if #points==2 and x==-points[2][1] and y==points[2][2] then
        local row = orient(y)
        return mark(a.both(a.eq(a.abs(dx),math.abs(x)),a.eq(dy,row)),{{x,row},{-x,row}})
    end
    local test,locations = nil,{}
    for i,point in ipairs(points) do
        local col,row = orient(point[1]),orient(point[2])
        locations[i] = {col,row}
        local match = a.both(a.eq(dx,col),a.eq(dy,row))
        test = test and a.either(test,match) or match
    end
    return mark(test,locations)
end
