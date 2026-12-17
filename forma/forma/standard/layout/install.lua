-- Keep relative allocation on the parent. Ordinary width and height
-- properties remain numeric and retain their existing binding contracts.
local Tracks = require("forma.standard.layout.tracks")
local function parse(list)
    local specs = {}
    for i,item in ipairs(list or {}) do specs[i] = Tracks.spec(item) end
    return specs
end

return function(F)
    Tracks.install(F)
    local distance = F.number { default = 0, min = 0 }
    local function create(spec, measure)
        local layout = F.layout {
            properties = { gap = distance, line_gap = distance, wrap = false, align = "start",
                justify = "start", viewport_width = distance, viewport_height = distance },
            measure = measure,
            arrange = function(a, plan)
                for i,pos in ipairs(plan) do a:place(i,pos[1],pos[2]) end
            end,
        }
        local fields = { line_gap = spec.row_gap or spec.gap or 0 }
        for k,v in pairs(spec) do
            if k ~= "tracks" and k ~= "columns" and k ~= "rows" and k ~= "direction" and k ~= "row_gap" then
                fields[k] = v
            end
        end
        return layout(fields)
    end
    function F.flex(spec)
        return create(spec,require("forma.standard.layout.flex")(parse(spec.tracks),spec.direction == "column"))
    end
    setmetatable(F.grid, { __call = function(_,spec)
        return create(spec,require("forma.standard.layout.grid")(parse(spec.columns),parse(spec.rows)))
    end })
end
