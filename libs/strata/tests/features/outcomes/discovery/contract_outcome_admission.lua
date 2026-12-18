-- Reject malformed captured and measured actions at the expression boundary.
-- A role-based distinct read should retain the first occurrence per subject.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("tests.contracts.check")
local O=require("lua.standard.outcomes.authoring.expressions")
local compile=require("lua.standard.outcomes.compilation.compiler")
local links=require("lua.standard.consequences")
local function award(id,n) return a.emit("Points",a.ref(id),n) end
local fact=D.context(D.fact("Points","who:ref n:int"),{who={role="subject"},n={role="quantity"}})
local setup={entities={{id=1},{id=2}},fields={{"score","int",0}},definitions={fact}}
local function action(steps)
    return R.action("Post",{params="",requires={},public=true,apply=steps})
end
local partial=links.index(D.compose(setup,action({a.emit("Missing")})))
C.equal("unknown fact",next(partial.produces("Post")),nil)
C.rejects("expected a public action",links.action,partial,"Missing")
local book=D.compose(setup,action({award(2,3),award(1,7),award(2,5)}))
local call=O.capture("result",a.invoke("Post"))
local rows=call:outcomes("Points",{distinctRole="subject"})
local function nothing() end
local _,why=rows:each("each",function() return nil,"refused" end)
C.equal("handler diagnostic",why,"refused")
local _,missing=rows:group():each("group",nothing)
C.equal("group diagnostic",missing,"missing group response")
local bad=rows:group({by=nothing})
C.rejects("incompatible outcome keys",bad.each,bad,"group",nothing)
local lower=compile(book,book.definitions)
for op,message in pairs({capture_action="expected one captured action",measure="expected one measured call"}) do
    for _,args in ipairs({{a.ref(1)},{a.invoke("Post"),a.invoke("Post")},{},{42},{{op="call",name="Post"}},false}) do
        C.rejects(message,lower,{{op=op,inputs=args or nil}})
    end
end
local total=rows:each("row",function(row)
    local id=row:role("subject")
    return {a.set(id,"score",row:role("quantity"))}
end)
table.insert(book.definitions,D.command("Run","",lower({call:run(),total})))
local s=require("lua.strata").open(arg[1],book)
C.command(s,1,"Run",{})
C.equal("first occurrence",s:get(2,"score"),3)
C.equal("other subject",s:get(1,"score"),7)
C.recover(s)
