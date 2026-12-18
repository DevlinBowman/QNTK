-- Check signed coordinate pairs before a catalog allocates any points.
-- Authoring tools can use the same checks without creating a board.
local sequence=require("lua.sequence")
local args=require("lua.authoring.arguments")
local M={}

local function integer(value)
    return type(value)=="number" and value%1==0 and math.abs(value)<=2147483647
end

function M.pair(point,label)
    assert(#sequence(point,label or "right, forward")==2 and integer(point[1]) and integer(point[2]),
        label and label.." expected two integers" or "expected integer right, forward")
    return point[1],point[2]
end

function M.validate(points,label)
    local seen={}
    for i,point in ipairs(sequence(points,label or "pattern offsets")) do
        local x,y=M.pair(point,label and label.."["..i.."]")
        local column=seen[x] or {}
        assert(not column[y],"duplicate pattern offset")
        column[y]=true
        seen[x]=column
    end
end

function M.check(pair,path)
    local x,y = M.pair(pair,path)
    return {x,y}
end

function M.Offset(dx,dy)
    return M.check({dx,dy},"Offset")
end

function M.Offsets(name)
    return args.call(name,function(points)
        M.validate(points,name)
        return require("lua.standard.symbols").define("Pattern",name,{offsets=points})
    end)
end

return args.exports("S.Space.",M)
