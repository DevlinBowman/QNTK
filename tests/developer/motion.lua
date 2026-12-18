-- Exercise one live attachment, a repeated child, and a separate local
-- preset without a chess rulebook, native engine, window or filesystem.
local Q = require("qntk")
local F = Q.forma
local motion = require("forma.prefabs.motion")
local Motion = require("developer.motion")
local preset = require("developer.motion.preset")
local Memoria = Q.memoria
local landing = motion.bounce {height=8}
local shared = motion.leap {anticipation=landing,landing=landing}
local cell = F.attach(F.visual {width=12,height=12,draw=function() end} {},"jump",shared)
local function forbidden() error("must not inspect unrelated attachments") end
cell = F.attach(cell,"other",{options=forbidden,extend=forbidden})
local ui = F.new()
local root = ui:mount(F.row {cell,cell})
local left,right = root:child(1),root:child(2)

local function edits()
    assert(left:behavior_names()[1]=="jump")
    assert(not Motion.open(left,"missing"))
    assert(not Motion.open(left,"other"))
    local editor = assert(Motion.open(left,"jump"))
    local stale = assert(Motion.open(left,"jump"))
    local state = editor:inspect()
    local height = state.tree.children.landing.fields.height
    assert(height.value==8 and height.default==6 and height.explicit)
    height.min = -10
    assert(not editor:set("landing.height",-1))
    assert(not editor:set("landing.height",0/0))
    assert(not editor:set("landing.duration",math.huge))
    assert(not editor:apply({["landing.height"]=false}))
    assert(not editor:apply({["landing.height"]=10,["landing.bad"]=1}))
    assert(left:behavior("jump")==shared)
    assert(editor:set("landing.height",0))
    assert(not stale:set("landing.height",10))
    local options = left:behavior("jump"):options()
    assert(options.anticipation==landing and options.landing:options().height==0)
    assert(right:behavior("jump")==shared)
    assert(editor:set("landing.duration",.25))
    assert(editor:reset("landing.height"))
    assert(left:behavior("jump"):options().landing:options().height==8)
    return editor
end

local function persistence(editor)
    local memory = Memoria.memory()
    local function open()
        return preset(Memoria.open {backend=memory,format="motion-v1"},"jump")
    end
    local original = open()
    assert(original:save(editor:inspect().overrides))
    local another = open()
    local saved = assert(another:load())
    assert(editor:reset() and left:behavior("jump")==shared)
    assert(editor:apply(saved))
    assert(left:behavior("jump"):options().landing:options().duration==.25)
    assert(another:save({["landing.height"]=9}))
    assert(not original:save(saved))
    assert(open():load()["landing.height"]==9)
end

local editor = edits()
persistence(editor)
ui:unmount()
assert(not editor:inspect() and not editor:reset())
print("Developer motion passed: scoped edits, reset, stale visit and separate presets")
