-- Advances use the board's clearance rule. Chess can require a starting
-- condition and grant a reply when this particular advance succeeds.
local Std = require("lua.standard")
local a = Std.Author

return function(use,ctx,derive)
    local allowed = Std.Space.CanAdvance(ctx.grid,use.offset,{orient=ctx.orient,jump=use.jump})
    if use.requires then allowed = a.and_then(derive("requires"),allowed) end
    local result = {allowed=allowed}
    if use.grants then
        result.grant = derive("grants",function(grant)
            return grant:build(ctx,use.offset[1],use.offset[2])
        end)
    end
    return result
end
