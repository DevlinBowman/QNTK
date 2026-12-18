-- Locate the sibling libraries relative to this checkout. Each entry point
-- loads only what it uses, so a headless match needs no LÖVE environment.
local file = debug.getinfo(1,"S").source
local root = assert(file:match("^@(.-)qntk%.lua$"), "load qntk.lua from the SDK directory")
local paths = {"?.lua","strata/?.lua","strata/?/init.lua","porta/?.lua","forma/?.lua","memoria/?.lua"}
for i,path in ipairs(paths) do paths[i] = root..path end
package.path = table.concat(paths,";")..";"..package.path

local modules = {
    strata="lua.strata",porta="porta",forma="forma",memoria="memoria",
}
local spatial = {Grid="matchGrid",Offset="offset",Offsets="offsets"}
local authoring = {View=true,Action=true,Concept=true,Parameter=true,Options=true}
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
    return root.."strata/build/libstrata"..assert(suffix,"provide the path to the native Strata library")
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
