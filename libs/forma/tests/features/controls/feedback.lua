-- Advance feedback with explicit time, including cancellation on early exit
-- and reduced-motion handling. None of these controls claims input.
local F=require("forma")
local fixture=require("tests.support.graphics.text")
fixture.graphics()
local kit=F.controls {font=fixture.font(12)}
local ui=F.new()
local tip=kit:tooltip {text="Open"}
local toast=kit:toast {text="Saved",duration=2}
local progress=kit:progress {value=.5}
local spinner=kit:spinner {reduced_motion=true}
local root=ui:mount(F.column {tip.body,toast.body,progress.body,spinner.body})
for i,w in ipairs({tip,toast,progress,spinner}) do w:bind(root:child(i)) end
tip:point(true)
tip:advance(.25)
tip:point(false)
tip:advance(1)
assert(not tip.visible and toast.visible)
tip:point(true)
tip:advance(.5)
toast:advance(2)
assert(tip.visible and not toast.visible)
progress:set(.75)
spinner:advance(1)
ui:draw()
assert(spinner.root:property("phase")==0 and progress.root:property("value")==.75)
assert(#ui:regions("action")==0)
