-- Wire the optional local match commands into Forma's screen controls.
local Input = {}

function Input.new(selection,spec)
    local match = selection.match
    local commands = {}
    if spec.undo then
        commands[spec.undo] = {
            enabled=function() return match.canUndo end,
            run=function() return match:undo() end,
        }
    end
    if spec.restart then
        local restart = spec.restart
        -- Preserve the established short form for a confirmed restart.
        if type(restart)~="table" then restart = {key=restart,confirm=true} end
        local key = assert(restart.key,"supply a restart key")
        assert(type(restart.confirm)=="boolean","specify whether to confirm restart")
        commands[key] = {confirm=restart.confirm,run=function() return match:restart() end}
    end
    local input = require("forma").selectionInput(selection,spec,match,commands)
    input.match = match
    return input
end

return Input
