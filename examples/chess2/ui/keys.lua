-- Use separate Forma keys for board squares and promotion choices even
-- when a piece kind and square have the same numeric game ID.
local Keys = {}

function Keys.square(id) return "s"..id end

function Keys.promotion(kind) return "p"..kind end

function Keys.value(key,choices)
    if key then return tonumber(key:match(choices and "^p(%d+)$" or "^s(%d+)$")) end
end

return Keys
