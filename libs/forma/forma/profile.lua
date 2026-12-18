-- Assemble Forma's public authoring and mounting API. Standard components
-- receive the same constructors as applications using require("forma").
local Definition = require("forma.authoring.definition")
local Properties = require("forma.authoring.properties")
local UI = require("forma.runtime.ui")

local function constructors()
    return {
        package = require("forma.authoring.packages").new,
        scope = require("forma.runtime.properties.package_scope").new,
        with_resources = Definition.with_resources,
        attach = Definition.attach,
        surface = require("forma.authoring.surface").new,
        bake = Definition.bake,
        shared = Definition.shared,
        canvas_pool = require("forma.runtime.rendering.canvas_pool").new,
        live = Definition.live,
        layout = Definition.layout,
        visual = Definition.visual,
        component = Definition.component,
        part = Definition.part,
        key = require("forma.authoring.structure").key,
        timing = require("forma.authoring.timing").new,
        replace = Definition.replace,
        property = Properties.property,
        record = require("forma.foundation.records").family,
        number = Properties.number,
        props = Properties.props,
        new = UI.new,
    }
end

local function base()
    local F = constructors()
    F.reflow = require("forma.standard.motion.reflow")
    F.gamepadKey = require("forma.standard.input.gamepad")
    F.navigation = require("forma.standard.input.navigation").new
    F.gesture = require("forma.standard.input.pointer.gesture").new
    require("forma.standard.input.pointer.drag").install(F)
    F.pointer = require("forma.standard.input.pointer.hover").new
    require("forma.standard.components.button")(F)
    local linear = require("forma.standard.layout.linear")
    F.row = linear(F, false)
    F.column = linear(F, true)
    function F.slot(name, fallback)
        return Definition.part(name, fallback or F.column {}, true)
    end
    F.grid = require("forma.standard.layout.adaptive_grid")(F)
    require("forma.standard.layout.install")(F)
    F.window = require("forma.standard.layout.virtual_window")
    F.hstack, F.vstack = F.row, F.column
    F.typography = require("forma.standard.text.typography")
    F.meter = require("forma.standard.components.meter")(F)
    require("forma.standard.assets.manager")(F)
    require("forma.standard.text.init")(F)
    require("forma.standard.assets.visual")(F)
    require("forma.standard.layout.placement")(F)
    F.panel = require("forma.standard.components.panel")(F)
    require("forma.standard.motion.transitions")(F)
    require("forma.standard.rendering.material")(F)
    return F
end

return function(profile)
    assert(profile=="core" or profile=="forms" or profile=="full","unknown Forma profile")
    local F=base()
    F.pixel_bake=Definition.pixel_bake
    F.pixels=require("forma.geometry.pixels")
    function F.grid.arena(spec) return require("forma.standard.arena.view")(F,spec) end
    require("forma.standard.pixels.art")(F)
    function F.blur(radius) return require("forma.standard.rendering.blur")(F,radius or 1) end
    if profile=="core" then return F end
    require("forma.standard.editing.field")(F)
    require("forma.standard.input.scroller")(F)
    F.touch=require("forma.standard.input.touch").new
    function F.controls(options)
        return require("forma.standard.controls.kit")(F,options or {})
    end
    F.actionRouter = require("forma.standard.input.actions.router").new
    F.selection = require("forma.standard.input.selection.model").new
    F.selectionInput = require("forma.standard.input.selection.controls").new
    F.bindEvents = require("forma.standard.input.love_events")
    if profile=="full" then
        function F.screen(layout,bindings,publication)
            return require("forma.standard.screen")(F,layout,bindings,publication)
        end
        require("forma.standard.playback.player")(F)
        require("forma.standard.playback.library")(F)
    end
    return F
end
