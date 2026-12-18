-- Verify smaller public profiles build independent APIs without replacing
-- the already loaded full distribution.
local build=require("forma.profile")
local core,forms=build("core"),build("forms")
assert(core.grid and core.ninepatch and not core.controls and not core.player)
assert(forms.controls and forms.editor and forms.scroll and not forms.player)
assert(require("forma").player)
local ui=core.new()
local label=ui:mount(core.text {text="Fit",width=20,wrap="none",fit=core.fit {
    fonts={require("tests.support.graphics.text").font(20),require("tests.support.graphics.text").font(10)}}})
assert(label:measurement().candidate==2)
