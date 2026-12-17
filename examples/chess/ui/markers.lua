-- Share the same shape and color vocabulary between board squares and the
-- sidebar switches. Shape distinguishes states even without color.
local g = love.graphics
local M = {mint={.37,.95,.74},coral={1,.43,.32},gray={.83,.87,.82}}
local dark = {.055,.16,.16}

local function diamond(x,y,r)
    g.polygon("fill",{x,y-r,x+r,y,x,y+r,x-r,y})
end

function M.draw(kind,x,y)
    g.setColor(dark)
    if kind=="mobile" then
        g.circle("fill",x,y,7)
        g.setColor(M.mint)
        g.circle("fill",x,y,4.5)
    elseif kind=="blocked" then
        g.rectangle("fill",x-8,y-4,16,8,4)
        g.setColor(M.gray)
        g.rectangle("fill",x-6,y-1.5,12,3,1.5)
    elseif kind=="danger" then
        diamond(x,y,10)
        g.setColor(M.coral)
        diamond(x,y,7.5)
        g.setColor(dark)
        g.rectangle("fill",x-1,y-4,2,5)
        g.circle("fill",x,y+3,1.2)
    end
end

function M.outline(color)
    g.setColor(color)
    g.setLineWidth(3)
    g.line(3,3,77,3,77,77,3,77,3,3)
end

return M
