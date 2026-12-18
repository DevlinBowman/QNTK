-- Describe immutable playback instructions using public Forma records.
-- Clip definitions describe poses. Each invocation names a distinct event source.
local Author = {}

function Author.time(value)
    assert(type(value) == "number" and value >= 0 and value < math.huge, "expected finite nonnegative time")
    return value
end

local function named(name)
    assert(type(name) == "string" and name ~= "", "expected a name")
    return name
end

local function compatible(required, actual)
    for field, value in pairs(required) do
        assert(type(actual[field]) == type(value), "incompatible output " .. field)
    end
end

function Author.sample(spec, progress)
    local values = spec.sample(progress)
    assert(type(values) == "table" and not getmetatable(values), "expected property values")
    if spec.initial then
        compatible(spec.initial, values)
        compatible(values, spec.initial)
    end
    return values
end

local function marker_times(spec, marks)
    local result = {}
    for name, time in pairs(marks or {}) do
        assert(not spec.loop, "loop markers require finite playback")
        assert(Author.time(time) <= spec.duration, "marker beyond duration")
        result[named(name)] = time
    end
    return result
end

local function definition(input, base)
    local spec = { clock = "motion" }
    for key, value in pairs(base or {}) do spec[key] = value end
    for key, value in pairs(input) do
        assert(key == "clock" or key == "duration" or key == "sample" or key == "marks"
            or key == "step" or key == "loop", "unknown clip field " .. tostring(key))
        spec[key] = value
    end
    named(spec.clock)
    Author.time(spec.duration)
    if spec.step then
        assert(Author.time(spec.step) > 0, "expected positive step")
        local count = math.floor(spec.duration / spec.step + 0.5)
        assert(count > 0 and count < math.huge and math.abs(count * spec.step - spec.duration)
            <= spec.duration * 2^-52, "step must divide duration")
        spec.count = count
    end
    assert(not spec.loop or spec.duration > 0, "expected positive loop duration")
    spec.marks = marker_times(spec, spec.marks)
    if base then
        for name in pairs(base.marks) do assert(spec.marks[name], "missing marker " .. name) end
    end
    spec.initial = Author.sample(spec, 0)
    for name in pairs(spec.initial) do named(name) end
    spec.final = Author.sample(spec, 1)
    return spec
end

local function clips(F, plan, invocation, resolve)
    local methods = {}
    local wrap, read
    wrap, read = F.record("Forma clip", methods, function(self, input)
        local target = assert(input and input.target, "missing clip target")
        return plan { kind = "clip", target = target, spec = read(self), definition = self }
    end)
    function F.clip(input) return wrap(definition(input)) end
    function methods:extend(input) return wrap(definition(input, read(self))) end
    function methods:preview(progress)
        assert(Author.time(progress) <= 1, "expected normalized progress")
        return Author.sample(read(self), progress)
    end
    function invocation:mark(name)
        local spec = resolve(self).spec
        assert(spec and spec.marks[name], "unknown marker " .. tostring(name))
        return plan { kind = "marker", source = self, name = name }
    end
end

local function group(kind, children, read)
    local list = {}
    for i, child in ipairs(children) do
        assert(read(child), "expected a playback plan")
        list[i] = child
    end
    for key in pairs(children) do assert(list[key], "expected ordered children") end
    assert(#list > 0, "expected playback children")
    return { kind = kind, children = list }
end

function Author.install(F)
    local invocation = {}
    local plan, read = F.record("Forma playback plan", invocation)
    clips(F, plan, invocation, read)
    function F.parallel(items) return plan(group("parallel", items, read)) end
    function F.sequence(items) return plan(group("sequence", items, read)) end
    function F.after(marker, child)
        assert(read(marker) and read(marker).kind == "marker", "expected a marker reference")
        return plan { kind = "after", marker = read(marker), child = child }
    end
    function F.wait(name) return plan { kind = "wait", name = named(name) } end
    function F.presented(target) return plan { kind = "view", target = assert(target, "missing view") } end
    function F.delay(duration, clock)
        return plan { kind = "delay", spec = { clock = named(clock or "motion"),
            duration = Author.time(duration), marks = {} } }
    end
    return read
end

return Author
