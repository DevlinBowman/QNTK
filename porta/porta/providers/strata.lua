-- Keep Strata optional and authoritative. Its player adapter owns disclosure,
-- grouping, prompts, previews, receipt creation and gameplay admission.
local Strata = {}

local function viewers(game)
    if game.player then return game.player end
    local bind = require("lua.viewer")
    local session = assert(game.session, "expected a Strata session or bound player factory")
    local surface = assert(game.surface, "supply the game's public surface")
    return function(actor) return bind(session, actor, surface) end
end

-- Preserve Strata's grouping without publishing repeated copies of the marked-up routes.
local function groups(page)
    local positions, result = {}, {}
    for i, row in ipairs(page.rows) do positions[row] = i end
    for row, alternatives in page:actions() do
        local group = { first = positions[row] }
        if alternatives then
            group.methods = {}
            for i, choice in ipairs(alternatives) do group.methods[i] = positions[choice] end
        end
        result[#result + 1] = group
    end
    return result
end

function Strata.new(game)
    local Player = require("lua.player")
    local player, endpoints = viewers(game), {}
    local function read(actor)
        if not endpoints[actor] then endpoints[actor] = assert(player(actor)) end
        local page, reason = Player.read(endpoints[actor])
        if not page then return nil, reason end
        page.groups = groups(page)
        return page
    end
    return { read = read, nextSeat = game.nextSeat, observe = game.observe, close = game.close }
end

return Strata.new
