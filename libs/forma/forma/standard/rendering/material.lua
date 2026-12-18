-- Bind each use of a shared native Shader from public pose and surface
-- data. A missing optional shader falls back on the same retained source.
local contracts = setmetatable({}, { __mode = "k" })

local function bind(shader, fields)
    assert(type(fields) == "table", "expected uniform values")
    local contract = contracts[shader]
    if not contract then
        contract = {}
        for name in pairs(fields) do
            assert(type(name) == "string", "expected uniform name")
            if shader.hasUniform then assert(shader:hasUniform(name), "unknown uniform " .. name) end
            contract[name] = true
        end
        contracts[shader] = contract
    end
    for name in pairs(contract) do assert(fields[name] ~= nil, "missing uniform " .. name) end
    for name in pairs(fields) do assert(contract[name], "unexpected uniform " .. name) end
    for name, value in pairs(fields) do shader:send(name, value) end
end

local function draw(g, canvas, alpha)
    assert(type(alpha) == "number" and alpha >= 0 and alpha <= 1, "invalid material opacity")
    g.setColor(alpha, alpha, alpha, alpha)
    g.draw(canvas)
end

return function(F)
    function F.material(spec)
        local source, uniforms, fallback = spec.shader, spec.uniforms, spec.fallback
        local managed = F.is_asset(source, "shader")
        assert(not F.is_asset(source) or managed, "expected shader asset")
        assert(not uniforms or type(uniforms) == "function", "expected uniform mapping")
        assert(not fallback or type(fallback) == "function", "expected fallback opacity function")
        return F.surface {
            padding = spec.padding,
            draw = function(pose, surface, borrow)
                local g, shader = love.graphics, source
                if managed then
                    assert(borrow, "shader requires UI resources")
                    shader = borrow(source):get()
                end
                local opacity = pose.opacity or 1
                if shader then
                    bind(shader, uniforms and uniforms(pose, surface) or {})
                    g.setShader(shader)
                else
                    g.setShader()
                    if fallback then opacity = opacity * fallback(pose, surface) end
                end
                draw(g, surface.canvas, opacity)
            end,
        }
    end
end
