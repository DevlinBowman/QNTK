-- An initial terminal state and simultaneous reasons use the same ordered
-- policy for direct admission, inspection and restored games.
local S=require("lua.standard")
local a=S.Author
local one=a.ref(1)
local score=a.get(one,"score")
local first,second=S.Symbol("Rule","Limit"),S.Symbol("Rule","Empty")
local defs=S.Definitions()
local winner=defs:query("Winner","","ref",a.ref(2))
local function play(initial,reverse)
    local rows={{reason=first,when=a.lt(0,score),winner=winner},{reason=second,when=a.eq(score,1)}}
    if reverse then rows[1],rows[2]=rows[2],rows[1] end
    local result=S.Match.outcomes("Result",rows)
    local go=S.Command("Go","",{a.guard(a.eq(result(),0),"closed"),a.set(one,"score",1)})
    local s=require("lua.strata").open(arg[1],S.Compose({
        entities={{id=1,score=initial},{id=2}},fields={{"score","int",0}},definitions={go},
    },result,defs:library()))
    if initial==0 then
        assert(S.Match.inspectResult(s,result,1).status=="ongoing")
        assert(s:submit(1,"Go",{}))
    end
    for _,view in ipairs({s,s:restore(s:save()),s:replay()}) do
        local before=view:save()
        local decision=S.Match.inspectResult(view,result,1)
        assert(decision.reason==rows[1].reason)
        assert((decision.winner==2)==(not reverse))
        assert(not view:submit(1,"Go",{}) and view:save()==before)
    end
end
play(0,false)
play(1,true)
