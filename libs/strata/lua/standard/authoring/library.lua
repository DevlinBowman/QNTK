-- Assemble reusable rulebook declarations at authoring time. The resulting game runs through the native API.
local families=require("lua.standard.authoring.definition")
local points=require("lua.standard.space.patterns.offsets")
local continuation=require("lua.standard.time.clock.continuation")
local pattern=require("lua.standard.space.patterns.projection")
local offsets=require("lua.standard.space.patterns.offset_range")
local range=require("lua.standard.space.range")
local membership=require("lua.standard.membership.define")
local D=require("lua.standard.definition")

---@class StrataGrouped
local standard = {
    -- Define and compose a rulebook
    Action=families.Action,
    Rule=require("lua.standard.authoring.rule").define,
    Concept=families.Concept,
    Thing=families.Thing,
    Parameter=require("lua.standard.authoring.parameter"),
    Options=require("lua.standard.authoring.options"),
    Definitions=require("lua.standard.definitions"),
    Symbols=require("lua.standard.symbols"),
    compose=D.compose,

    -- Create subjects and describe their state
    Creation=require("lua.standard.creation"),
    Presence=require("lua.standard.presence"),
    Traits=require("lua.standard.traits"),
    Condition=require("lua.standard.state.condition"),
    Quantity=require("lua.standard.state.quantity"),
    Resource=require("lua.standard.resource"),
    Allocation=require("lua.standard.state.allocation"),
    Zone=require("lua.standard.membership.zone"),
    Attachment=require("lua.standard.membership.attachment"),
    Relationship={define=membership.relationship},
    transfer=require("lua.standard.membership.operations").transfer,
    Distribution=require("lua.standard.collections.distribution"),

    -- Declare work and reserve its costs
    Declaration=require("lua.standard.declaration"),
    Targets=require("lua.standard.targets"),
    Selection=require("lua.standard.selection"),
    Allowance=require("lua.standard.allowance"),
    Once=require("lua.standard.allowance.once"),
    Payment=require("lua.standard.payment"),

    -- Coordinate turns and pending work
    Participants=require("lua.standard.participants.roster"),
    Match=require("lua.standard.match"),
    Priority=require("lua.standard.priority"),
    Pending=require("lua.standard.pending"),
    Program=require("lua.standard.program"),
    Timing=require("lua.standard.timing"),
    Prefabs=require("lua.standard.prefabs"),

    -- React, intervene and settle mandatory work
    Bindings=require("lua.standard.watch"),
    WatchSnapshot=require("lua.standard.watch.snapshot"),
    Modifiers=require("lua.standard.modifiers"),
    Reactions=require("lua.standard.timing.reactions.dispatch"),
    replacement=require("lua.standard.intervention.replacement"),
    Prevention=require("lua.standard.prevention"),
    Veto=require("lua.standard.intervention.veto"),
    Consequence=require("lua.standard.settlement.consequence").define,
    Settlement=require("lua.standard.settlement.waves"),

    -- Inspect play and expose player decisions
    History=require("lua.standard.history"),
    Takeback=require("lua.standard.takeback"),
    Route=require("lua.viewer.route"),
    View=require("lua.viewer.view"),

    Space={
        matchGrid=require("lua.standard.space.patterns.grid"),
        offset=points.Offset,
        offsets=points.Offsets,
        traversal=require("lua.standard.space.traversal"),
        offsetRange=offsets.define,
        contains=offsets.contains,
        movement=require("lua.standard.space.movement"),
        range=range.range,
        within=range.within,
        neighbors=require("lua.standard.space.neighbors"),
        patterns=require("lua.standard.space.patterns.catalog"),
        grid=require("lua.standard.space.grid"),
        pattern=pattern.define,
        project=pattern.project,
        at=pattern.at,
        displacement=pattern.displacement,
    },
    Time={
        period = require("lua.standard.history.period").define,
        clock=require("lua.standard.clock").define,
        choice=continuation.inspect,
        preview=continuation.preview,
        transition=continuation.transition,
        duration=require("lua.standard.time.scheduling.duration"),
        schedule=require("lua.standard.time.scheduling.schedule"),
        expiration=require("lua.standard.time.scheduling.expiration").define,
    },
}

return standard
