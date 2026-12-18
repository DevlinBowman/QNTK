-- Offer one transferable motion preset per LÖVE application. Reading it
-- never applies it automatically or changes a match checkpoint.
local record = require("developer.motion.preset")

return function(filesystem)
    local preset
    return function(operation,editor)
        if not preset then
            if not filesystem.createDirectory("developer") then return nil,"Cannot create preset directory" end
            local store = require("qntk").memoria.open {
                location=filesystem.getSaveDirectory().."/developer",format="qntk-motion-v1",
            }
            local candidate = record(store,"motion")
            local values,issue = candidate:load()
            if not values and issue.code~="missing" then return nil,tostring(issue) end
            preset = candidate
        end
        if operation=="save" then
            local state,why = editor:inspect()
            if not state then return nil,why end
            local ok,issue = preset:save(state.overrides)
            if not ok then return nil,"Save failed. Reload before retrying. "..tostring(issue) end
            return true
        end
        local values,issue = preset:load()
        if not values then
            return nil,issue.code=="missing" and "No saved preset yet" or tostring(issue)
        end
        return editor:apply(values)
    end
end
