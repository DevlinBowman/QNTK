-- Compose damage with a bounty on each destruction from that exact call.
-- A containing ability can embed the same steps or invoke the named strike.
local C = require("lua.standard.content")
local D = require("lua.standard.definition")
local a = require("lua.author")
local Strike = {}

function Strike.steps(unit,amount)
    local call = C.capture("impact",a.invoke("Damage",unit,amount))
    return {
        call:run(),
        call:outcomes("Destroyed"):each("loss",function(row)
            return {a.invoke("Reward",row:role("subject"),row.position)}
        end),
    }
end

function Strike.install(book)
    local steps = Strike.steps(a.arg("unit"),a.arg("amount"))
    return C.install(book,D.ability("Strike","unit:ref amount:int",steps))
end

return Strike
