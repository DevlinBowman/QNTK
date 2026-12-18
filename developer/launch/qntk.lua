-- The dev launcher selects this entry point through its own Lua path.
-- Reuse the regular application adapter with a development-owned mount.
local path = debug.getinfo(1,"S").source
local root = assert(path:match("^@(.-)developer/launch/qntk%.lua$"))
local Q = assert(loadfile(root.."qntk/qntk.lua"))()
function Q.run(app)
    local install = require("qntk.application.love")
    local tools = require("developer.host.lifecycle")(root.."developer/window")
    local source = require("developer.strata.source").new()
    local function open(game,options)
        return source:open(Q.match,game,options)
    end
    install(app,open,function(layout,profile)
        return tools:mount(Q.screen,layout,profile,source)
    end)
    tools:bind(love)
end
return Q
