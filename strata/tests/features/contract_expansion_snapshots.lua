-- A copied use keeps its producer's original check across declaration
-- snapshots. A lookalike or changed nested value cannot inherit approval.
local S=require("lua.standard.symbols")
local record,verify=S.expansions("parcel",nil,true)
local _,foreign=S.expansions("foreign",nil,true)
local plain,localOnly=S.expansions("ordinary")
local source=record({load={weight=3}})
local parcel=S.define("Concept","Parcel",{job=source,plain=plain({amount=1})})
assert(verify(parcel.job) and not foreign(parcel.job))
assert(not verify({load={weight=3}}) and not localOnly(parcel.plain))
source.load.weight=4
assert(not pcall(verify,source) and verify(parcel.job))
local detached=parcel.job
detached.load.weight=5
assert(not pcall(verify,detached))
assert(verify(parcel.job))
