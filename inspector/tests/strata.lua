-- Follow the companion's issued links across a real chess move. Compare
-- each displayed value with its owner and verify that inspection is passive.
local function browse(go,page,label)
    for i,row in ipairs(page.rows) do
        if row.link and row.label==label then return go("browse",i,page.version) end
    end
    error("Missing link "..label.." in "..page.title)
end

local function objects(go,field,s)
    local square = go("tab","strata")
    assert(square.title:find("Square e2") and square.title:find("#15"))
    assert(field(square,"unit")==s:at(nil,15,"unit").." · int")
    assert(browse(go,square,"ep").title:find("White · #1"))
    assert(go("history").title==square.title)
    local group = go("back")
    assert(group.total==#s:entities() and field(group,"Object #15")=="Square e2")
    assert(field(group,"Object #1")=="White" and field(group,"Object #2")=="Black")
    assert(field(group,"Object #66")=="Square h8" and #group.rows==math.min(group.total,group.capacity or group.total))
    assert(browse(go,group,"Object #66").title:find("#66"))
    assert(go("history").total==group.total)
    assert(go("forward").title:find("#66"))
    local root = go("root")
    local fields = browse(go,root,"Fields")
    assert(field(browse(go,fields,"unit"),"type")=="int")
    local definitions = browse(go,go("root"),"Definitions")
    assert(field(browse(go,definitions,"Move"),"kind")=="command")
    local records = browse(go,go("root"),"Records")
    local symbols = browse(go,records,"Symbol")
    local key = s:record_keys("Symbol")[1]
    assert(browse(go,symbols,key).total>0)
    local list = browse(go,go("root"),"Objects")
    return browse(go,list,"Object #1")
end

local function trace(go,field,s)
    local root = go("tab","trace")
    local journal = browse(go,root,"Journal")
    assert(journal.total==s:size() and journal.rows[1].label:find("finish Move"))
    local position
    for i=s:size(),1,-1 do
        local entry = s:entry(i)
        if entry.kind=="finish" and entry.name=="InCheck" then position=i break end
    end
    local parent = s:entry(assert(position)).parent
    local label = position.." · finish InCheck"
    local finish = browse(go,journal,label)
    local occurrence = browse(go,finish,"Occurrence")
    local chain = "begin Move / "..parent.." · begin InCheck / "..label.." / Occurrence"
    assert(table.concat(occurrence.tree," / "):find(chain,1,true))
    local caller = go("branch",4,occurrence.version)
    assert(caller.title:find("begin InCheck"))
    local restored = go("history")
    assert(restored.title==occurrence.title)
    local complete = go("branch",2,restored.version)
    assert(complete.total==s:size() and complete.rows[1].label:find("finish Move"))
    local move = browse(go,go("root"),"1 · begin Move")
    local args = browse(go,browse(go,move,"Occurrence"),"inputs")
    local _,promotion = field(args,"promotion")
    assert(not args.rows[promotion].link)
    local source = browse(go,args,"source")
    assert(source.tab=="strata" and source.title:find("#"..s:occurrence(s:event(1)).inputs.source.."$"))
    assert(go("history").title==args.title)
    go("back")
    move = go("back")
    local validate = browse(go,move,"2 · begin ValidateMove")
    assert(field(validate,"Parent"):find("begin Move"))
    local inputs = browse(go,browse(go,validate,"Occurrence"),"inputs")
    for key,v in pairs(s:occurrence(s:event(2)).inputs) do assert(field(inputs,key)==tostring(v)) end
    go("back")
    go("back")
    local parent = browse(go,go("back"),"Explanation")
    local effects = browse(go,parent,"effects")
    assert(effects.total==#s:explain(s:event(1)).effects and effects.total>0)
    return source.title
end

return function(go,field,match)
    local s,decision = match.session,match.decision
    local checkpoint = s:save()
    assert(not match:controls().session)
    local one = objects(go,field,s)
    local changes = browse(go,one,"Changes")
    local row = changes.rows[1]
    assert(row.label:find("write turn") and row.value:find("1 → 2"))
    local write = browse(go,browse(go,changes,row.label),"Occurrence")
    assert(field(write,"subject")=="1" and field(write,"after")=="2")
    go("tab","runtime")
    assert(go("tab","strata").title==write.title)
    local linked = trace(go,field,s)
    assert(go("tab","strata").title==linked)
    assert(s:save()==checkpoint and match.decision==decision)
    local prior = go("tab","trace")
    assert(match:undo())
    local fresh = go("browse",1,prior.version)
    assert(not fresh.back and not fresh.history and field(fresh,"Journal")=="0 events")
    assert(field(go("tab","strata"),"Objects")==#match.session:entities().." live")
    go("tab","trace")
    require("inspector.tests.outcomes")(go,field,browse,match)
    go("tab","motion")
    print("Strata inspector passed: objects, catalog, nested calls, writes, evidence and branch replacement")
end
