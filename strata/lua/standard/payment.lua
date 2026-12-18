-- Assemble the public payment constructors and inspection calls. Named costs
-- and price rules use the same instruments as inline payments.
local instruments=require("lua.standard.payment.costs.instruments")
local products=require("lua.standard.payment.selection.products")
local receipts=require("lua.standard.payment.settlement.receipts")
local resolution=require("lua.standard.payment.consent.resolution")

local P={
    Resource=instruments.Resource,
    Selection=instruments.Selection,
    Operation=instruments.Operation,
    link=require("lua.standard.payment.costs.bindings").link,
    library=require("lua.standard.payment.library").build,
    offers=require("lua.standard.payment.offers.declaration"),

    All=require("lua.standard.payment.settlement.plan"),
    Any=require("lua.standard.payment.consent.alternatives"),
    Resolution=resolution.declare,
    Obligation=require("lua.standard.obligation.commitment").declare,
    reversal=require("lua.standard.payment.settlement.reversal"),

    product=products.requireProduct,
    present=products.present,
    products=products.inspect,
    events=receipts.events,
    inspect=receipts.inspect,
    inspectResolution=resolution.inspect,
    inspectStep=resolution.inspectStep,
    inspectObligation=require("lua.standard.obligation.evidence").inspect,
}

function P.pricing(name,spec)
    return require("lua.standard.payment.pricing.bill")(P,name,spec)
end

function P.Cost(label,spec)
    return require("lua.standard.payment.costs.declaration").define(P,label,spec)
end

return require("lua.authoring.arguments").exports("S.Payment.",P)
