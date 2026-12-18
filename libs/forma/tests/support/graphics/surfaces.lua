-- Record actual resource calls separately from Forma counters, including
-- the order of shader changes, draws and native releases.
local Fixture = require("tests.support.graphics.text")

local function recording(g)
    local push, pop, draw = g.push, g.pop, g.draw
    local stack = {}
    g.samples, g.images, g.freed, g.regions, g.compiles = {}, {}, {}, {}, 0
    function g.push(mode)
        stack[#stack + 1] = g.shader or false
        push(mode)
    end
    function g.pop()
        g.shader = table.remove(stack) or nil
        pop()
    end
    function g.setShader(shader) g.shader = shader end
    function g.draw(object, quad)
        assert(not object.released and object ~= g.getCanvas())
        local alpha = select(4, g.getColor())
        g.samples[#g.samples + 1] = { shader = g.shader, alpha = alpha, quad = quad, object = object,
            value = g.shader and g.shader.value, target = g.getCanvas() }
        if not object.image then draw(object) end
    end
end

local function native(g)
    local function release(self)
        assert(not self.released)
        self.released = true
        g.freed[#g.freed + 1] = self
    end
    function g.newImage(path)
        assert(path ~= "missing", "missing image")
        local image = { image = true, path = path, release = release }
        function image:setFilter(min, mag) self.min, self.mag = min, mag end
        function image:getDimensions()
            if path == "tiny" then return 1, 1 end
            if path == "large" then return 864, 96 end
            return 432, 48
        end
        g.images[#g.images + 1] = image
        return image
    end
    function g.newQuad(x, y, w, h)
        local quad = { x = x, y = y, w = w, h = h, release = release }
        g.regions[#g.regions + 1] = quad
        return quad
    end
    function g.newShader(code)
        g.compiles = g.compiles + 1
        assert(code ~= "missing", "unavailable shader")
        local shader = { release = release, code = code, sends = 0 }
        function shader:send(name, value)
            assert(not self.released)
            self[name], self.sends = value, self.sends + 1
        end
        return shader
    end
    function g.newFont(size)
        local font = Fixture.font(size)
        font.release = release
        return font
    end
end

return function()
    local g = Fixture.graphics()
    recording(g)
    native(g)
    return g
end
