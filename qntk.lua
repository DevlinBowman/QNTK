-- Locate the sibling libraries relative to this checkout. Each entry point
-- loads only what it uses, so a headless match needs no LÖVE environment.
local file = debug.getinfo(1,"S").source
local root = assert(file:match("^@(.-)qntk%.lua$"), "load qntk.lua from the SDK directory")
local paths = {"?.lua","strata/?.lua","strata/?/init.lua","porta/?.lua","forma/?.lua","memoria/?.lua"}
for i,path in ipairs(paths) do paths[i] = root..path end
package.path = table.concat(paths,";")..";"..package.path

local modules = {
    strata="lua.strata",porta="porta",forma="forma",memoria="memoria",
    Grid="qntk.authoring.grid",
    Options="qntk.authoring.options",View="qntk.interaction.view",
    Parameter="qntk.authoring.parameter",Route="qntk.interaction.route",
}
local qntk = setmetatable({},{__index=function(api,key)
    if key=="Concept" or key=="Action" then
        return require("qntk.authoring.definition")[key]
    end
    if key=="Offset" or key=="Offsets" then
        return require("qntk.authoring.offset")[key]
    end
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

function qntk.selection(match,fields)
    return require("qntk.interaction.selection").new(match,fields)
end

function qntk.screen(layout,profile)
    return require("qntk.application.screen")(layout,profile)
end

function qntk.run(app)
    return require("qntk.application.love")(app,qntk.match,qntk.screen)
end

return qntk
