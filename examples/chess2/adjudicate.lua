-- Present the rulebook's reason and winner to the two chess interfaces.
local C = require("chess")
local S = require("strata").Std

return function(session,turn)
    local result=S.MatchInspectResult(session,C.Result,turn)
    return result.reason and result.reason.name,result.winner
end
