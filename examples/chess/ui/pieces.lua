-- Draw six original silhouettes in an 80-unit square. Each piece shares the
-- same plinth and contrasting edge so both sides read on either tile.
local g = love.graphics
local face,edge
local function shape(...)
    local points = {...}
    g.setColor(edge)
    g.setLineWidth(4)
    g.polygon("line",points)
    g.setColor(face)
    g.polygon("fill",points)
end

local function ball(x,y,r)
    g.setColor(edge)
    g.circle("fill",x,y,r+2)
    g.setColor(face)
    g.circle("fill",x,y,r)
end

local function mark(...)
    g.setColor(edge)
    g.setLineWidth(2.5)
    g.line(...)
end

local function neck(w)
    shape(40-w,32,40+w,32,54,57,26,57)
    shape(27,33,53,33,51,37,29,37)
end

local function pawn()
    neck(6)
    ball(40,25,10)
end

local function knight()
    shape(25,57,41,33,51,20,58,31,59,47,55,57)
    shape(22,18,35,22,32,33)
    shape(34,25,32,12,44,19)
    shape(18,36,31,20,42,18,51,20,53,29,35,40,21,43)
    g.setColor(edge)
    g.circle("fill",32,28,2.3)
    mark(35,40,45,34,46,30)
    mark(52,29,55,42)
end

local function bishop()
    neck(7)
    ball(40,13,3)
    shape(40,16,52,28,49,35,31,35,28,28)
    mark(33,22,41,30)
end

local function rook()
    shape(28,28,52,28,54,57,26,57)
    shape(20,18,60,18,57,31,23,31)
    mark(33,16,33,24)
    mark(47,16,47,24)
    mark(27,36,53,36)
end

local function queen()
    neck(9)
    shape(20,23,60,23,52,35,28,35)
    shape(20,23,32,32,28,35)
    shape(31,31,40,15,49,31)
    ball(20,21,3)
    ball(40,14,3)
    ball(60,21,3)
    mark(26,32,54,32)
end

local function king()
    neck(8)
    g.setColor(edge)
    g.setLineWidth(8)
    g.line(40,9,40,26)
    g.line(32,16,48,16)
    g.setColor(face)
    g.setLineWidth(4)
    g.line(40,10,40,25)
    g.line(33,16,47,16)
    shape(24,24,56,24,58,29,51,36,29,36,22,29)
end

local paint = {pawn, knight, bishop, rook, queen, king}
local ivory, ink = {1,.963,.85}, {.075,.143,.147}
return function(piece)
    g.push("all")
    g.setLineJoin("bevel")
    g.setColor(.04,.1,.1,.19)
    g.ellipse("fill",40,65,24,4)
    face = piece>0 and ivory or ink
    edge = piece>0 and ink or {.81,.87,.77}
    paint[math.abs(piece)]()
    shape(24,56,56,56,61,62,61,64,19,64,19,62)
    g.pop()
end
