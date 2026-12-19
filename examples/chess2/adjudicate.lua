-- Both consumers read the outcome of the same session, including a replay.
local C = require("chess")

return function(session,turn)
    local code = session:query(turn,C.Result,{})
    if code==0 then return end
    local outcome = C.Result.outcomes[code]
    local winner = outcome.winner and session:query(turn,outcome.winner,{turn})
    return outcome.reason.name,winner
end
