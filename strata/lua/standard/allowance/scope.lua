-- Resolve one subject's current opening for counted uses and single-use
-- reservations. An unopened or ended visit has no spendable rights.
local a=require("lua.author")
local M={}

function M.boundary(spec)
    local value=spec.boundary
    if spec.beat then
        assert(value==nil,"choose a beat or a boundary")
        value=assert(spec.beat.boundary,"expected a clock beat")
    end
    if spec.manual then
        assert(not value,"manual renewal cannot also follow a boundary")
        return
    end
    assert(value,"missing allowance boundary")
    if type(value)=="function" then return value end
    return function() return value end
end

function M.active(boundary)
    return a.negate(a.eq(boundary,a.opening()))
end

return M
