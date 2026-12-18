-- Hand control to the pending defender and resume that exact decision
-- from the match checkpoint. Win by disabling the opposite core.
local Power = require("rules.power")
return {
    configuration={declaration=Power.reactor,defaults=Power.defaults},
    players=2,rules=require("rules.game"),surface=require("surface"),
    entityNames={"North","South","North escort","South escort"},
    save={name="relay",format="relay-v1"},
    seat=function(s)
        for id=1,2 do if s:pending(id) then return id end end
        return s:get(1,"turn")
    end,
    result=function(view)
        for id=1,2 do if view.board[id].core==0 then return "Player "..(3-id).." wins" end end
    end,
}
