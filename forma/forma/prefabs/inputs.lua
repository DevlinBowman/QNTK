-- Publish the defaults of each constructor and resolve named or scripted
-- arguments once at binding time, outside the clip sampler.
local F = require("forma")
local I = {}
local input,read = F.record("Prefab input")

function I.input(key,default)
    assert(type(key)=="function" or type(key)=="string","expected name or function")
    return input {key=key,default=default}
end

local function copy(value)
    if type(value)~="table" or getmetatable(value) then return value end
    local result = {}
    for key,item in pairs(value) do result[key] = copy(item) end
    return result
end

function I.merge(base,patch)
    local result = copy(base)
    for k,v in pairs(patch or {}) do result[k] = copy(v) end
    return result
end

function I.resolve(value,use)
    local ref = read(value)
    if not ref then return value end
    if type(ref.key)=="function" then return ref.key(use) end
    local supplied = use.inputs and use.inputs[ref.key]
    if supplied==nil then supplied = ref.default end
    assert(supplied~=nil,"missing input "..ref.key)
    return supplied
end

-- Playback stamps and durations scale together so a speed control has
-- identical semantics for sprite feedback and independent motion.
function I.timing(spec)
    local speed = spec.speed
    assert(type(spec.duration)=="number" and spec.duration>=0 and spec.duration<math.huge,
        "expected finite nonnegative duration")
    assert(type(speed)=="number" and speed>0 and speed<math.huge,"expected positive speed")
    local marks = {}
    for name,at in pairs(spec.marks or {}) do marks[name] = at/speed end
    return spec.duration/speed,marks
end

function I.constructor(defaults,build)
    local methods = {}
    function methods:parameters() return copy(defaults) end
    local wrap = F.record("Prefab constructor",methods,function(_,options)
        return build(options or {})
    end)
    return wrap({})
end

return I
