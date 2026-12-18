-- Build numeric easing and single-body layers using only public constructors.
-- Layout owns the resting box and presentation owns its temporary pose.
return function(F)
    function F.transition(spec)
        for key in pairs(spec) do
            assert(key == "duration" or key == "ease", "unknown transition field " .. tostring(key))
        end
        local ease = spec.ease
        assert(ease == nil or type(ease) == "function", "transition.ease expects a function")
        return F.timing {
            duration = spec.duration,
            sample = function(from, to, t)
                local u = t
                if ease then u = ease(t) end
                return (1 - u) * from + u * to
            end,
        }
    end

    F.layer = F.layout {
        projected = true,
        properties = { progress = 0, opacity = F.number { default = 1, min = 0, max = 1 } },
        measure = function(m)
            assert(m.count == 1, "layer expects one body")
            return m:measure(1)
        end,
        arrange = function(a) a:place(1, 0, 0) end,
    }
end
