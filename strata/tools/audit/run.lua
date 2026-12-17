-- Print observations separately from regression tests so today's limitations never become required behavior.
local Session=require("lua.strata")
local library=assert(arg[1],"pass the path to the Strata library")
local function open(spec) return Session.open(library,spec) end
for _,pillar in ipairs({"interaction","abilities"}) do
    require("tools.audit."..pillar)(open,print)
end
