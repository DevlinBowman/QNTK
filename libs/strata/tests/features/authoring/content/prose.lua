-- Check that changing the game changes the language and that the emitted
-- ability uses the original game procedures, permissions and state.
local P=require("lua.prose")
local S=require("lua.strata")
local C=require("lua.standard.content")
local D=require("lua.standard.definition")
local a=require("lua.author")
local book=dofile("../../examples/strata/inventory.lua")
local params="hero:ref item:ref"
local aliases,env=P.parameters(params)
local r=P.new(book,{aliases=aliases})
local inputs={member="item",owner="hero",x=2,y=3}
local sentence=assert(r:phrase("Pack.move",inputs))
assert(sentence=="Pack.move owner hero member item x 2 y 3")
assert(not r:parse("Pack.add owner hero member item"))
assert(not r:parse("Pack.at owner hero x 2 y 3"))
assert(not r:parse(sentence.." please"))
assert(not r:phrase("Pack.move",{member="item",owner="hero",x=2}))
assert(not pcall(P.new,book,{actions={["Pack.move"]={forms={"move {member}"}}}}))
local custom=P.new(book,{aliases=aliases,extra={ref={hero={"my pack"}}},
    actions={["Pack.move"]={forms={"move {member} in {owner} to {x}, {y}"}}}})
assert(custom:phrase("Pack.move",inputs)=="move item in hero to 2, 3")
local text="Move item in my pack to 2, 3."
local ability,why=custom:ability("Relocate",params,text,env)
assert(ability,why)
local format=require("tools.prose.format")
local emitted=assert(loadstring(format(ability)))()
local game=C.install(book,{emitted})
table.insert(game.definitions,D.command("Repack","item:ref",{a.invoke("Relocate",a.actor(),a.arg("item"))}))
local s=S.open(arg[1],game)
assert(s:submit(1,"Store",{3,1,1}))
assert(not s:submit(2,"Repack",{3}))
assert(s:submit(1,"Repack",{3}))
assert(s:query_items(1,"Pack.at",{1,2,3})[1]==3 and s:save()==s:replay():save())

-- Only distinct destinations may introduce ambiguity for the same tokens.
local grammar=require("lua.prose.grammar")
local alias=require("lua.prose.aliases")
local forms={}
local lookup=alias.install(forms,{ref={box={"red, box","red , box"}}})
assert(#lookup("RED , BOX")==1 and grammar.parse(forms,"ref","red, box"))
local collision={}
alias.install(collision,{ref={box={"red, box"},crate={"red , box"}}})
local ambiguous,why=grammar.parse(collision,"ref","red, box")
assert(not ambiguous and why:find("ambiguous",1,true))
