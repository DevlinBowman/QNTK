-- Connect Forma's selection callbacks to the active participant. Keep each
-- issued row intact when mapping public route fields to display keys.
local Selection = {}

function Selection.new(match,fields)
    local locate = fields
    if type(fields)~="function" then locate = require("lua.standard").View.locator(fields) end
    local selection = require("forma").selection {
        publication=function() return match.decision end,
        items=function() return match.routes or {} end,
        locate=locate,
        preview=function(row) return match:preview(row) end,
        activate=function(row) return match:play(row) end,
    }
    selection.match,selection.fields = match,fields
    return selection
end

return Selection
