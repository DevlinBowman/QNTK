-- Install an additional source of permission without opening any other Move requirement.
-- The trusted package chooses the allowed duration. A restricted Ability can only request that grant.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local W=require("lua.standard.watch")
local C=require("lua.standard.content")
local unit=a.arg("unit")
local passage,turn=1,1

return function(book)
    local rules={
        definitions={
            D.export(D.procedure("PermitPassage","unit:ref",{
                a.guard(a.invoke("Combatant",unit),"subject"),
                a.guard(a.eq(a.controller(),a.get(unit,"control")),"authority"),
                a.discard(a.invoke("Bind",passage,a.controller(),unit,1,turn,0)),
            })),
            D.fact("TurnEnd","player:ref"),
        },
        rules={W.expire_at("EndPassage","TurnEnd",turn,function(grant)
            return a.eq(a.get(grant,"holder"),a.arg("player"))
        end)},
    }
    local game=D.compose(book,W.library(1),rules)
    local blockers=a.invoke("Blockers",a.arg("to"))
    local friendly=a.filter(blockers,"other",a.eq(a.get(a.var("other"),"control"),a.controller()))
    local eligible=a.both(a.eq(a.count(blockers),1),a.eq(a.count(friendly),1))
    local held=a.eq(a.get(a.var("pass"),"holder"),a.controller())
    local passes=a.filter(W.match(passage,unit,"grant"),"pass",a.both(held,eligible))
    game=R.extend(game,"EnterSpot",{Passage={priority=30,bindings=passes}})
    local api=C.interface(game)
    return C.install(game,{D.ability("Crossing","unit:ref",{api.PermitPassage{unit=unit}})})
end
