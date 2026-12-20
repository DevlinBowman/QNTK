-- Assemble the public QNTK API from the independent libraries distributed
-- beside this package. Loading QNTK alone starts no match or window.
local file = debug.getinfo(1,"S").source
local directory = assert(file:match("^@(.-)qntk%.lua$"), "load QNTK from its package directory")
local libs = directory.."../libs/"
local paths = {
    directory.."?.lua",
    libs.."strata/?.lua", libs.."strata/?/init.lua",
    libs.."porta/?.lua", libs.."forma/?.lua", libs.."memoria/?.lua",
}
package.path = table.concat(paths,";")..";"..package.path

local modules = {
    Std="lua.standard",strata="lua.strata",porta="porta",forma="forma",memoria="memoria",
}
local spatial = {Grid="matchGrid",Offset="offset",Offsets="offsets"}
local authoring = {View=true,Rule=true,Action=true,Concept=true,Parameter=true,Options=true}
---@class QNTK
---@field Std StrataStandard
local qntk = setmetatable({},{__index=function(api,key)
    if authoring[key] then return require("lua.standard")[key] end
    if spatial[key] then return require("lua.standard").Space[spatial[key]] end
    if not modules[key] then return end
    local library = require(modules[key])
    rawset(api,key,library)
    return library
end})

local function native()
    local override = os.getenv("QNTK_STRATA")
    if override and override~="" then return override end
    local suffix = ({OSX=".dylib",Linux=".so"})[require("ffi").os]
    return libs.."strata/build/libstrata"..assert(suffix,"provide the path to the native Strata library")
end

-- Use the same engine for standalone rule checks and playable matches.
function qntk.check(spec, onError, onWarning)
    return qntk.strata.check(native(), spec, onError, onWarning)
end

function qntk.content(files)
    return require("qntk.application.content")(files)
end

function qntk.match(game,options)
    options = options or {}
    return require("qntk.session.match").open(game,options,options.library or native())
end

function qntk.bindRoute(route)
    return require("qntk.interaction.route")(route)
end

function qntk.Route(...)
    local declare = require("lua.standard").Route(...)
    return function(...) return qntk.bindRoute(declare(...)) end
end

function qntk.selection(match,fields)
    return require("qntk.interaction.selection").new(match,fields)
end

function qntk.screen(layout,profile)
    local publication = layout.match and function() return layout.match.decision end
    return qntk.forma.screen(layout,profile,publication)
end

function qntk.run(app)
    return require("qntk.application.love")(app,qntk.match,qntk.screen)
end

return qntk
