-- Project Public Pixel at the active device resolution. Draw each glyph
-- one-to-one on the physical grid even in a scaled or letterboxed viewport.
local F = require("forma")
local g = love.graphics
local project = F.typography.projector {
    hinting="mono",filter="nearest",
    metrics=function(size,scale)
        return "assets/fonts/PublicPixel.otf",size*scale,1
    end,
}

local function fit(value,size,scale,width)
    local font = project(size,scale)
    if not width then return font end
    local available = width*scale
    local measured = font:getWidth(value)
    if measured<=available+1e-6 then return font end
    local pixels = math.floor(font:getHeight()*available/measured+1e-6)
    return project(pixels,1)
end

return function(value,size,x,y,color,width)
    local _,_,scale = F.pixels.axes(g)
    local font = fit(value,size,scale,width)
    x,y = F.pixels.origin(x,y+(size-font:getHeight()/scale)/2,g)
    g.setFont(font)
    g.setColor(color)
    g.print(value,x,y,0,1/scale,1/scale)
end
