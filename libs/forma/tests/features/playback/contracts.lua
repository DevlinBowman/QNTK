-- Reject incompatible declarations and conflicts before the current run
-- loses its rights. A failed sample releases only its own presentation.
local F = require("forma")
local T = require("tests.support.assertions")
local Tile = require("tests.support.applications.motion").tile

local function contracts(api)
    local ui, card = T.mount(F.layer { body = Tile {} })
    local p = F.player(ui)
    local times = { go = 0.5 }
    local Move = api.tween { duration = 1, property = "offset_x", from = 0, to = 1, marks = times }
    local function reject(plan, fragment)
        T.reject(function() p:play(plan, { owner = card }) end, fragment)
    end
    T.reject(function() Move:extend { duration = -1 } end, "finite")
    T.reject(function() Move:extend { marks = {} } end, "missing marker")
    T.reject(function() Move:extend { sample = function() return { x = 1 } end } end, "incompatible")
    T.reject(function() Move {} end, "target")
    T.reject(function() p:advance(0/0) end, "finite")
    T.reject(function() p:set_rate("flow", math.huge) end, "finite")
    local a, b = Move { target = card }, Move { target = card }
    reject(F.parallel { a, b }, "unordered writers")
    reject(F.after(a:mark("go"), b), "missing marker")
    reject(F.sequence { F.after(a:mark("go"), b), a }, "cycle")
    reject(F.parallel { a, F.after(a:mark("go"), b) }, "unordered writers")
    reject(F.sequence { Move:extend { loop = false } { target = card:child(1) }, a }, "unknown property")
    local loop = api.frames { count = 3, interval = 1, loop = true }
    reject(F.sequence { loop { target = card }, a }, "unbounded")
    local other, target = T.mount(Tile {})
    reject(Move { target = target }, "this UI")
    times.go = 5
    local run = p:play(F.sequence { a, b }, { owner = card })
    reject(a, "already reserved")
    T.reject(function() card:set("offset_x", 0) end, "reserved")
    p:advance(1.5)
    assert(#p:drain() == 2 and card:presented("offset_x") == 0.5)
    assert(run:cancel() and #run:explain().nodes == 0)
    card:set("offset_x", 4)
end

local function failure(api)
    local ui, card = T.mount(F.layer { body = Tile {}, transitions = { scale = F.transition { duration = 1 } } })
    local p = F.player(ui)
    local Bad = F.clip { duration = 1, marks = { skipped = 0 },
        sample = function(t) return { scale = t == 0.5 and -1 or 1, offset_x = t } end }
    card:set("scale", 2)
    T.reject(function() p:play(Bad { target = card }, { owner = card }) end, "transition")
    card:settle("scale")
    local run = p:play(Bad { target = card }, { owner = card })
    local Good = api.tween { duration = 0.5, property = "offset_y", from = 0, to = 5 }
    local good = p:play(Good { target = card }, { owner = card })
    T.reject(function() p:advance(0.5) end, "at least")
    assert(run:status() == "cancelled" and good:status() == "finished")
    assert(card:presented("offset_x") == 0 and card:presented("offset_y") == 5 and #p:drain() == 0)
    local Invalid = api.tween { duration = 1, property = "scale", from = 2, to = -1 }
    T.reject(function() p:play(Invalid { target = card }, { owner = card }) end, "at least")
    assert(card:presented("scale") == 1)
    local Unsafe = F.clip { duration = 1, sample = function(t)
        if t == 0.5 then card:set("offset_y", 99) end
        return { scale = 1 }
    end }
    p:play(Unsafe { target = card }, { owner = card })
    T.reject(function() p:advance(0.5) end, "during evaluation")
    assert(card:presented("offset_y") == 5)
    local meter = ui:mount(F.meter {})
    local Width = api.tween { duration = 1, property = "value", from = 0, to = 1 }
    T.reject(function() p:play(Width { target = meter:part("bar") }, { owner = meter }) end, "bound")
end

local function endpoint()
    local ui, card = T.mount(F.layer { body = Tile {} })
    local p = F.player(ui)
    local Stepped = F.clip {
        duration = 1, step = 0.25, sample = function(t) return { offset_x = t } end,
    }
    local plan = Stepped { target = card }
    for _, split in ipairs({ true, false }) do
        local run = p:play(plan, { owner = card })
        if split then p:advance(0.75) end
        p:advance(split and 0.25 or 1)
        assert(card:presented("offset_x") == 1 and run:status() == "finished")
    end
end

local function reset(api)
    local ui, card = T.mount(F.layer { body = Tile {} })
    local p = F.player(ui)
    local Move = api.tween { duration = 1, property = "scale", from = 1, to = 2, marks = { started = 0 } }
    local runs = {}
    for i = 1, 3 do
        runs[i] = p:play(Move { target = card }, { owner = card, lane = "slot" })
    end
    p:reset()
    for _, run in ipairs(runs) do assert(run:status() == "cancelled") end
    assert(p:advance(3) == 0 and #p:drain() == 0)
    local run = p:play(Move { target = card }, { owner = card })
    ui:mount(Tile {})
    assert(run:status() == "cancelled" and p:stats().active == 0 and #p:drain() == 0)
end

return function(api)
    contracts(api)
    failure(api)
    reset(api)
    endpoint()
end
