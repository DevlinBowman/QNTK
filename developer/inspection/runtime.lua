-- Inspect the same participant publication and playback counters used
-- by the mounted screen. No storage, host session or methods enter the tree.
local Rows = require("developer.inspection.rows")

local function snapshot(screen,preview)
    local match = screen.layout.match
    local root = {UI=screen.ui:stats(),Playback=screen.player and screen.player:stats()}
    if preview then root.Motion = preview:report() end
    if love.timer and love.timer.getFPS then root.FPS = love.timer.getFPS() end
    if match then
        for _,key in ipairs({"seat","revision","canUndo","view","routes","answers","request","result"}) do
            root[key] = match[key]
        end
    end
    return root
end

return function(screen,path,offset,preview)
    return Rows.tree("Runtime",snapshot(screen,preview),path,offset)
end
