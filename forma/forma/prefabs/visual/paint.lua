-- Bind a visual effect to a normal numeric progress property. Callers
-- can collect its palette samples or paint them directly through LÖVE.
local F = require("forma")
local I = require("forma.prefabs.inputs")
local space = require("forma.prefabs.spatial")
local Paint = {}
local methods = {}

local function play(self,use)
    return self:clip(use) {target=use.target}
end
local wrap,read = F.record("Visual effect",methods,play)

function Paint.define(name,defaults,render)
    defaults.speed,defaults.property,defaults.grid = 1,name,1
    return I.constructor(defaults,function(options)
        return wrap {spec=I.merge(defaults,options),render=render}
    end)
end

function methods:extend(options)
    return wrap {spec=I.merge(read(self).spec,options),render=read(self).render}
end

function methods:options() return I.merge(read(self).spec) end

function methods:bind(use)
    local spec = self:options()
    for key,value in pairs(spec) do spec[key] = I.resolve(value,use) end
    return wrap {spec=spec,render=read(self).render}
end

function methods:clip(use)
    use = use or {}
    local s = read(self:bind(use)).spec
    local duration,marks = I.timing(s)
    return F.tween {
        property=s.property,from=0,to=1,clock=s.clock or use.clock,marks=marks,
        duration=duration,ease=s.ease,
    }
end

function methods:emit(t,context,plot)
    local effect = read(self)
    local s = effect.spec
    assert(t>=0 and t<=1 and s.grid>0 and s.grid<math.huge,"invalid progress or pixel grid")
    if s.count~=nil then assert(s.count>=0 and s.count%1==0,"expected nonnegative integer count") end
    if s.radius then assert(math.abs(s.radius)<math.huge,"expected finite radius") end
    if s.inner then assert(math.abs(s.inner)<math.huge,"expected finite inner radius") end
    local origin = space.center(context.at or context)
    local function pixel(x,y,ink)
        local color = ink or context.ink or s.ink
        assert(color,"supply an ink or a colored sprite")
        local grid = s.grid
        plot(math.floor((origin.x+x)/grid+.5)*grid,math.floor((origin.y+y)/grid+.5)*grid,color,grid)
    end
    effect.render(s,t,context,pixel)
end

function methods:draw(t,context,g)
    g = g or love.graphics
    g.push("all")
    local ok,err = pcall(self.emit,self,t,context,function(x,y,ink,size)
        g.setColor(ink[1],ink[2],ink[3],ink[4] or 1)
        g.rectangle("fill",x,y,size,size)
    end)
    g.pop()
    if not ok then error(err,0) end
end

function Paint.line(pixel,grid,x,y,u,v,ink)
    if x==u and y==v then return pixel(x,y,ink) end
    local count = math.max(1,math.ceil(math.max(math.abs(u-x),math.abs(v-y))/grid))
    assert(count<math.huge,"expected finite line length")
    for i=0,count do pixel(x+(u-x)*i/count,y+(v-y)*i/count,ink) end
end

-- Stateless per-index noise makes particles repeatable across frame rates.
function Paint.noise(seed,index)
    local x = math.sin(seed*37.9+index*47.1)*8379.17
    return x-math.floor(x)
end
return Paint
