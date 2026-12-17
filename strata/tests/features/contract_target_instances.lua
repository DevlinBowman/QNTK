-- A reused pair must preserve its own anchor, caller dependencies and
-- result identity even when the caller already owns a generated name.
local S=require("lua.standard")
local T=S.Targets
local define=S.Symbols.define
local unit=define("Concept","Unit")
local all=define("Selector","All",{result=unit})
local near=define("Selector","Near",{result=unit,anchor=unit})
local reserved=T.bind("lead_2",all)
local lead=T.bind("lead",all)
local follower=T.bind("peer",near,{anchor=lead,exclude=reserved})
local root=T.instances({reserved})
local first=root.child({lead,follower})
local second=root.child({lead,follower})
local a,b=first.targets,second.targets
assert(a[1]==lead and a[2]==follower and b[1].name=="lead_3" and b[2].name=="peer_2")
assert(b[2].anchor==b[1] and b[2].exclude==reserved and follower.anchor==lead)
local read=second.child({}).read
local input={name="lead",subject=lead,selector=near,earlier=reserved}
local output=read(input)
assert(output.subject==b[1] and input.subject==lead and output.name=="lead")
assert(output.selector==near and output.earlier==reserved and first.read(lead)==lead)
assert(not pcall(root.read,lead))
local foreign=T.bind("lead",all)
assert(read(foreign)==foreign)
local third=root.child({foreign})
assert(root.read(foreign)==third.targets[1])
assert(not pcall(root.child,{lead,foreign}))
