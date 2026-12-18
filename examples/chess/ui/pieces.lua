-- Each piece sheet has four poses per side. Legal destinations reuse
-- the selected sprite and phase, with a smaller silhouette over captures.
local F = require("forma")
local Motion = require("forma.standard.pixels.motion")
local still = {0,0,0,0}
local B = require("rules.board")
local markers = require("ui.markers")
local g = love.graphics
local square = {x=0,y=0,w=80,h=80}
local frames = {width=16,height=16,columns=4,count=8}
local corner = {x=3,y=3,w=36,h=36}
local catalog = F.assets {name="chess.pieces"}
local definitions = require("pieces.catalog").items()
local pieces = {}
for kind,name in ipairs(B.pieceNames) do
    local appearance = definitions[kind].appearance
    pieces[kind] = catalog:sheet(name,{
        image={path=appearance.path,pixel=true},
        frames=frames,
    })
end
local effect = catalog:shader("status",{code=require("ui.piece_effect")})

local Pieces = {}

-- The bottom row of every pose contains the feet. Exclude the shader's
-- outline padding, using the same physical pixel fit as the full sprite.
function Pieces.footprint(viewportScale,kind)
    local fit = math.min(square.w/(frames.width+2),square.h/(frames.height+2))
    local pitch = F.pixels.scale(fit,viewportScale*F.pixels.dpi(g))
    return {depth=pitch*frames.height/2,left=3*pitch,right=(kind==B.pawn and 2 or 3)*pitch}
end

local function drawPose(sheet,frame,box,style,shader)
    local pickup = style.pickup
    local w,h = sheet:dimensions()
    local x,y,scale = F.pixels.fit(box,w+2,h+2,g)
    if pickup then
        local sx,sy = pickup.scaleX or 1,pickup.scaleY or 1
        local u,v = (pickup.pivotX or .5)-.5,(pickup.pivotY or .5)-.5
        -- Reserve both sides of the quad for extension about an off-center pivot.
        local spanX = w*math.max(1,sx+2*math.abs(u*(1-sx)))+2
        local spanY = h*math.max(1,sy+2*math.abs(v*(1-sy)))+2
        local px,py,width,height,transform,steps = Motion.project(pickup,box,spanX,spanY,scale,g,style.pixelMode)
        shader:send("deform",{sx,sy,u*w,v*h})
        shader:send("pixelMotion",transform)
        shader:send("outlineRadius",steps)
        g.draw(sheet:get(),sheet:quad(frame),px,py,0,width/w,height/h,w/2,h/2)
        shader:send("pixelMotion",still)
        return
    end
    local sx,sy = scale*(w+2)/w,scale*(h+2)/h
    g.draw(sheet:get(),sheet:quad(frame),x,y,0,sx,sy)
end

local function draw(borrow,value,phase,style)
    local sheet = borrow(pieces[math.abs(value)])
    local frame = phase + (value<0 and 4 or 0)
    local shader = borrow(effect):get()
    local previous = g.getShader()
    shader:send("mobile",style.mobile or false)
    shader:send("danger",style.danger or false)
    shader:send("projection",style.projection or false)
    shader:send("outlineInk",markers.mint)
    g.setShader(shader)
    g.setColor(1,1,1,1)
    drawPose(sheet,frame,style.capture and corner or square,style,shader)
    g.setShader(previous)
end

function Pieces.draw(borrow,input,info,frame,pickup)
    draw(borrow,info.value,frame,{
        mobile=input.mobility and info.mobility=="mobile",
        danger=input.danger and info.attackers~=nil,
        pickup=pickup,pixelMode=input.pixelMode,
    })
end

function Pieces.project(borrow,source,frame,capture)
    draw(borrow,source.value,frame,{projection=true,capture=capture})
end

return Pieces
