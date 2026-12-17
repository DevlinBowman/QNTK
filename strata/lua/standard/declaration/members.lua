-- Derive host commands and viewer choices from the same live member records.
-- Retain only identity from a submitted option and let native guards decide legality.
local Targets=require("lua.standard.targets.request")

local function describe(session,subject,ids,spec,expand)
    local rows={}
    local function append(row,id)
        row.member,row[spec.source]=id,subject
        if spec.describe then spec.describe(session,row) end
        rows[#rows+1]=row
    end
    for _,id in ipairs(ids) do
        local key=session:get(id,spec.key)
        local row=session:record(spec.records,tostring(key))
        append(row,id)
        if expand then
            for _,method in ipairs(row.methods or {}) do append(method,id) end
        end
    end
    return rows
end

local function commands(api,source)
    local function inputs(s,option)
        return api.method(s,option),{option[source],option.member}
    end

    function api.choices(s,player,option,bindings)
        local row,base=inputs(s,option)
        if not row.route then return nil,{} end
        return Targets.choices(s,player,row,base,bindings)
    end

    function api.check(s,player,option,bindings)
        local row,base=inputs(s,option)
        if not row.route then return {ok=false,status="blocked",reason="passive ability"} end
        return Targets.check(s,player,row,base,bindings)
    end

    function api.project(s,player,option,bindings)
        local row,base=inputs(s,option)
        assert(row.route,"cannot project a passive ability")
        return Targets.project(s,player,row,base,bindings)
    end

    function api.play(s,player,option,bindings)
        local row,base=inputs(s,option)
        if not row.route then return nil,"passive ability" end
        return Targets.submit(s,player,row,base,bindings)
    end
end

local function candidate(s,player,row,source,presentation)
    local data=presentation.data or {}
    data.source,data.member,data.method=row[source],row.member,row.method
    local price=presentation.price
    local offer=Targets.candidate(s,player,row,{row[source],row.member},{
        label=presentation.label or row.name,data=data,
        references={"source","member","value",{key="occurrence",kind="work"}},
        describe=function(input,id)
            if input.kind=="event" then return {occurrence=id} end
            local detail=presentation.describe and presentation.describe(id,input) or {}
            if price and input.priced then detail.costs=price(row,id) end
            detail.value=id
            return detail
        end,
    })
    if offer and price then
        table.insert(offer.references,"payerSource")
        offer.present=function(details)
            details.costs,details.payerSource=price(row)
            return details
        end
    end
    return offer
end

return function(spec)
    local api={}
    local source=assert(spec.source,"missing member source")
    function api.method(session,option)
        local key=tostring(option.key)
        if not session:has_record(spec.records,key) then return {} end
        local row=session:record(spec.records,key)
        if row.method==option.method then return row end
        for _,choice in ipairs(row.methods or {}) do
            if choice.method==option.method then return choice end
        end
        return {}
    end
    function api.members(s,subject,actor)
        return describe(s,subject,s:query(actor or 1,spec.members,{[source]=subject}),spec,false)
    end
    function api.options(s,actor,subject)
        return describe(s,subject,s:query(actor,spec.options,{[source]=subject}),spec,true)
    end
    function api.offer(out,s,actor,subject,present)
        for _,row in ipairs(api.options(s,actor,subject)) do
            if row.route then
                local display=present and present(row) or {}
                local offer=candidate(s,actor,row,source,display)
                if offer then out[#out+1]=offer end
            end
        end
    end
    commands(api,source)
    return api
end
