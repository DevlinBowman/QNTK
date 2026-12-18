-- Compile named offers to the same checks, choices and receipts as explicit
-- payment plans. An optional request uses the normal decision protocol.
local a=require("lua.author")
local D=require("lua.standard.definition")
local compilePlan=require("lua.standard.payment.settlement.plan")
local compileAlternatives=require("lua.standard.payment.consent.alternatives")
local resolution=require("lua.standard.payment.consent.resolution")
local unpackValues=table.unpack or rawget(_G,"unpack")
local source,payer=a.arg("source"),a.arg("payer")
local params="source:ref payer:ref"
local context={origin=source,source=source,payer=payer}

-- Resolve a method through the exact decision and receipt. Repeated calls
-- and nested reactions must never consult a global last payment.
local function results(codes)
    local decision=a.arg("decision")
    local valid=a.is_event("Payment.decision",decision)
    local paid=a.event_arg("Payment.decision",decision,"paid")
    local receipt=a.event_arg("Payment.decision",decision,"receipt")
    local method=a.invoke("Payment.methodFor",receipt)
    local id=a.event_arg("Payment.method",a.var("method"),"method")
    local defs={D.export(D.guarded_query("Paid","decision:event","bool",valid,paid,false))}
    defs[#defs+1]={kind="query",name="PaidMethod",params="decision:event",result="int",body={
        a.let("code",0),
        a.when(a.invoke("Paid",decision),{
            a.let("method",method),
            a.when(a.is_event("Payment.method",a.var("method")),{
                a.assign("code",a.get(a.recover(id),"paymentMethod")),
            }),
        }),
        a.finish(a.var("code")),
    }}
    for code,key in ipairs(codes) do
        local matches=a.eq(a.invoke("PaidMethod",decision),code)
        defs[#defs+1]=D.export(D.query("PaidWith."..key,"decision:event","bool",matches))
    end
    return {fields={{"paymentMethod","int",0}},definitions=defs}
end

local function alternatives(records,allocate,name,offer,codes,option)
    local methods,options={},{}
    for i,method in ipairs(offer.methods) do
        if not codes[method.id] then
            codes[#codes+1]=method.id
            codes[method.id]=#codes
        end
        local id=allocate({paymentMethod=codes[method.id]})
        records[tostring(id)]=method
        methods[i]=a.ref(id)
        options[i]=option(method.costs,context)
    end
    return compileAlternatives(name..".methods",{params=params,payer=payer,source=source,
        methods=methods,options=options})
end

local function ordinary(types)
    return function(costs,ctx)
        local terms={}
        for i,item in ipairs(costs) do
            terms[i]=assert(types[item.resource],"unknown cost"):build(item,ctx)
        end
        return {terms=terms}
    end
end

return function(declarations,allocate,option,types)
    option=option or ordinary(types)
    local keys,parts,codes={},{},{}
    local records={}
    for name in pairs(declarations) do keys[#keys+1]=name end
    table.sort(keys)
    for _,name in ipairs(keys) do
        local entry=declarations[name]
        local offer=entry.contract
        local plan
        if offer.methods then
            plan=alternatives(records,allocate,name,offer,codes,option)
            parts[#parts+1]=plan
        else
            local spec=option(offer.costs,context)
            spec.source,spec.payer=source,payer
            plan=compilePlan(spec)
        end
        local payment=resolution.declare(entry.symbol,{params=params,plan=plan,direct=offer.methods~=nil,
            optional=offer.optional,prompt=offer.prompt,result="decision"})
        parts[#parts+1]=payment
    end
    return D.compose({records={PaymentMethod=records}},results(codes),unpackValues(parts))
end
