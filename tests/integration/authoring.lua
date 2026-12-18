-- Exercise the developer API with non-chess declarations and an existing
-- targeted courier command, including publication failure and stale branches.
local Q = require("qntk")
local P = Q.Parameter
local S = require("lua.standard")
local courier = require("examples.strata.courier.dispatch")

local function declarations()
    assert(Q.Action==S.Action and Q.Concept==S.Concept and Q.Parameter==S.Parameter)
    assert(Q.Grid==S.Space.matchGrid and Q.Offset==S.Space.offset and Q.Offsets==S.Space.offsets)
    assert(Q.Options==S.Options)
    assert(not pcall(Q.Offset,0,1,2) and not pcall(Q.Offsets "Jump",{{0,1}},{}))
    assert(not pcall(Q.Grid,{width=2,height=2,blockedBy=false}))
    assert(not pcall(P.integer,0,5,1))
    local Work = Q.Action "Work" {amount=P.optional(P.integer(1,5),1)}
    local Carry = Work:define "Carry" {
        build=function(use,scale) return use.amount*scale end,
    }
    local Job = Q.Concept "Job" {steps=P.many(Work.check)}
    local step = Carry {}
    local dispatch = Job "Dispatch" {steps={step,Carry {amount=2}}}
    step.amount = 5
    assert(dispatch.steps[1].amount==1 and dispatch.steps[2].amount==2)
    assert(dispatch.steps[1].definition==Carry.symbol and dispatch.extends==Job.symbol)
    local graph = S.Symbols.catalog()
    local parts = Work:compose(dispatch,"steps",3,graph:scope(dispatch))
    assert(parts[1]==3 and parts[2]==6)
    local uses = graph:records().Symbol[dispatch.id].applications
    assert(uses["steps.1"].definition==Carry.symbol.id and uses["steps.2"].role=="steps")
    assert(uses["steps.1"].values.amount==1 and uses["steps.2"].values.amount==2)
    assert(not pcall(Carry,{amount=2},{requires=false}))
    assert(not pcall(Carry,{amount=0}) and not pcall(Carry,{cost=1}))
    local foreign = Q.Action "Carry" {}
    assert(not pcall(Job "Bad",{steps={foreign {}}}))
    step.amount = 0
    assert(not pcall(Job "Bad",{steps={step}}))
    assert(not pcall(Job "Bad",{steps={[2]=Carry {}}}))
end

local function projection()
    local route = Q.Route "Dispatch" {
        source={input="parcel",as="from",reference=true},target="depot",choice="method",
    }
    local offer = route:offer {parcel=2,depot=3,method=0,price=15}
    assert(offer.data.from==2 and offer.data.method==0 and offer.references[1]=="from")
    assert(offer.args.price==15 and not offer.data.price)
    local row = {name="Dispatch",data=offer.data}
    local selection = route:selection {decision={},routes={{name="Other"},row}}
    assert(selection:activate(2) and selection.targets[3].direct==row)
    assert(not pcall(route.offer,route,{parcel=2}))
end

local game = {
    rules=courier.build,undo=true,save={name="courier",format="courier-v1"},
    surface=function(session)
        return {disclosure="legal",candidates=S.Targets.offers(session,1,{courier.action})}
    end,
}

local function leaf(ui)
    local root = assert(ui.routes[1])
    assert(not ui:choices({route=root.route,more=true}))
    local parcel = assert(ui:choices(root)).routes[1]
    local destination = assert(ui:choices(parcel)).routes[1]
    assert(not ui:choices(destination))
    return destination,parcel
end

local function delivery()
    local options = {library=arg[1],backend=Q.memoria.memory()}
    local first,stale = assert(Q.match(game,options)),assert(Q.match(game,options))
    local ui = first:controls()
    local destination,parcel = leaf(ui)
    local other = leaf(stale:controls())
    local before = first.session:save()
    assert(not ui:play(other) and not stale:play(destination))
    assert(ui:preview(destination) and first.session:save()==before)
    assert(ui:play(destination) and first.session:get(2,"location")==4)
    assert(not ui:choices(parcel) and not ui:play(destination))
    assert(not stale:play(other) and stale.session:get(2,"location")==3)
    assert(not stale:preview(other))
    stale:close()
    local restored = assert(Q.match(game,options))
    assert(restored.session:get(2,"location")==4 and not restored:play(destination))
    restored:close()
    assert(ui:undo() and first.session:save()==before)
    assert(not ui:play(destination) and not ui:choices(parcel))
    first:close()
end

declarations()
projection()
delivery()
print("Authoring, scoped branches, disclosure, undo, conflicts and recovery passed")
