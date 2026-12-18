-- Attach QNTK Inspector to the game's match and screen only when the
-- launcher selects this entry point through qntk dev.
local path = debug.getinfo(1,"S").source
local root = assert(path:match("^@(.-)inspector/launch/qntk%.lua$"))
local Q = assert(loadfile(root.."qntk/qntk.lua"))()
function Q.run(app)
    local install = require("qntk.application.love")
    local inspector = require("inspector.host.lifecycle")(root.."inspector/window")
    local source = require("inspector.strata.source").new()
    local function open(game,options)
        return source:open(Q.match,game,options)
    end
    install(app,open,function(layout,profile)
        return inspector:mount(Q.screen,layout,profile,source)
    end)
    inspector:bind(love)
end
return Q
