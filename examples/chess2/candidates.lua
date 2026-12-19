-- Route discovery expands dependent inputs once for preview and headless play.
-- The caller's Strata decision API checks the complete proposed command.
local C = require("chess")
local Move = require("route")

return function(session)
    return Move:candidates(session,{
        sources=function(s,actor) return s:query(actor,C.Sources,{}) end,
        targets=C.Destinations,
        choices=function(s,actor,from,to)
            if s:query(actor,C.Promotes,{from,to})==1 then return C.PromotionOptions:values() end
            return {0}
        end,
    })
end
