-- Offer convenience constructors for common samples and entrances.
-- Applications can replace each one with their own public Lua composition.
local function frameMarks(count, step, indices)
    local marks = {}
    for name, index in pairs(indices or {}) do
        assert(index >= 1 and index <= count and index % 1 == 0, "invalid marker frame")
        marks[name] = (index - 1) * step
    end
    return marks
end

return function(F)
    function F.tween(input)
        local field, from, to = input.property, input.from, input.to
        local ease = input.ease or function(t) return t end
        return F.clip {
            clock = input.clock, duration = input.duration, marks = input.marks,
            sample = function(t) return { [field] = from + (to - from) * ease(t) } end,
        }
    end

    function F.frames(input)
        local field, count, step = input.property or "frame", input.count, input.interval
        assert(count >= 1 and count % 1 == 0 and step > 0, "expected positive frame count and interval")
        local marks = frameMarks(count, step, input.marks)
        return F.clip {
            duration = count * step, clock = input.clock, marks = marks, loop = input.loop, step = step,
            sample = function(t)
                local index = math.floor(t * count)
                if (index + 1) / count <= t then index = index + 1 end
                return { [field] = math.min(count, 1 + index) }
            end,
        }
    end

    function F.stagger(input)
        local list = {}
        for i, child in ipairs(input.children) do
            list[i] = F.sequence { F.delay((i - 1) * input.interval, input.clock), child }
        end
        return F.parallel(list)
    end

    function F.departure(visit)
        local canvas, w, h, padding = visit:take_bake()
        local Body = F.visual {
            width = w, height = h,
            draw = function()
                local g = love.graphics
                g.setBlendMode("alpha", "premultiplied")
                g.setColor(1, 1, 1, 1)
                if padding and padding > 0 then g.translate(-padding, -padding) end
                g.draw(canvas)
            end,
        }
        return F.layer { hit = "none", body = F.live(Body {}) }, canvas
    end
end
