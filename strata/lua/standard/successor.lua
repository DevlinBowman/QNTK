-- Advance through an ordered roster, wrapping when the prior holder is last or absent.
-- Priority can supply a captured order while participants can compute a live one.
local a=require("lua.author")
local roster=a.var("roster")
return function(name,order)
    local first=a.nth(roster,1)
    local seat=a.var("seat")
    return {kind="query",name=name,params=order and "holder:ref" or "holder:ref roster:list",result="ref",body={
        a.let("roster",order or a.arg("roster")),
        a.guard(a.lt(0,a.count(roster)),order and "no eligible participant" or "empty priority order"),
        a.let("take",false),a.let("next",first),
        a.each(roster,"seat",{
            a.when(a.var("take"),{a.assign("next",seat)}),
            a.assign("take",a.eq(a.arg("holder"),seat)),
        }),
        a.finish(a.var("next")),
    }}
end
