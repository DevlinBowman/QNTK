-- Exercise pickup through the mounted board. Check the actual draw origin,
-- sprite clock and capture lifetime without opening a window.
local snapshot = require("tests.animation").snapshot
local B = require("ui.coordinates")
local feel = require("ui.motion.profile")

local function carriedPiece(screen,g)
    local board,targets,held = snapshot(screen,g)
    return board,targets,assert(held)
end

local function mouse(screen,phase,x,y)
    screen:pointer("mouse","mouse",1,phase,x,y)
end

local function swing(screen,g)
    local input = screen.input
    local before = snapshot(screen,g)
    mouse(screen,"press",386,547)
    screen:point(389,547)
    assert(not input.pickup)
    screen:point(466,547)
    local board,targets,held = carriedPiece(screen,g)
    assert(not board.e2 and targets.e3 and targets.e4)
    assert(held.mobile and held.sheet==before.e2.sheet)
    -- The chosen grip sits 18 units left and 9 above the center of e2.
    local pose = input.pickup
    assert(pose.u==22/80 and pose.v==31/80 and held.transform[4]>0)
    local c,s = math.cos(pose.angle),math.sin(pose.angle)
    assert(math.abs(held.x-(466+c*18-s*9))<=2)
    assert(math.abs(held.y-(547+s*18+c*9))<=2)
    screen:update(.25)
    local paused,_,back = carriedPiece(screen,g)
    assert(back.frame~=held.frame and paused.d2.x==board.d2.x)
    assert(back.transform[4]<0 and pose.scale>1 and back.y~=held.y)
    screen:update(1)
    local _,_,rest = carriedPiece(screen,g)
    assert(math.abs(pose.angle)<.08 and math.abs(rest.x-466-18*pose.scale)<3)
    screen:point(404,396)
    assert(input.preview.id==B.id("e4"))
    screen:leave()
    local restored,_,carried = snapshot(screen,g)
    assert(not carried and restored.e2 and not input.move.selected)
end

local function interruptions(screen,g)
    local input = screen.input
    mouse(screen,"press",84,636)
    screen:point(84,476)
    assert(not input.pickup)
    mouse(screen,"release",84,476)
    mouse(screen,"press",404,556)
    screen:update(.4)
    assert(input.pickup)
    mouse(screen,"release",404,556)
    assert(not input.pickup and input.move.selected==B.id("e2"))
    screen:cancel()
    screen:pointer("touch",11,"contact","press",404,556)
    screen:pointer("touch",11,"contact","move",404,396)
    screen:pointer("touch",12,"contact","release",404,396)
    assert(input.pickup)
    screen:pointer("touch",11,"contact","release",404,316)
    local board,_,held = snapshot(screen,g)
    assert(not board.e2 and held and input.flight and not input.move.selected)
    screen:update(1.5)
    board,_,held = snapshot(screen,g)
    assert(board.e2 and not held and not input.flight)
end

local function snapped(screen,g,step)
    mouse(screen,"press",404,556)
    -- Measure horizontal steps independently of the vertical bob.
    screen:point(484,556)
    local _,_,first = carriedPiece(screen,g)
    screen:point(484+step*.25,556)
    local _,_,near = carriedPiece(screen,g)
    screen:point(484+step,556)
    local _,_,nextPixel = carriedPiece(screen,g)
    assert(first.x==near.x and nextPixel.x==first.x+step)
    screen:point(445,451)
    screen:update(.05)
    local _,_,swung = carriedPiece(screen,g)
    assert(swung.x%step==0 and swung.y%step==0)
    assert(swung.angle==0 and swung.transform[4]~=0)
    assert(swung.scale*16/swung.transform[1]==step and swung.radius*step==4)
    screen:point(404,396)
    assert(screen.input.preview.id==B.id("e4"))
    screen:cancel()
end

-- Sample actual rendered centers at 60 Hz. With the pointer between two
-- empty rows, the bottom of the 64-unit sprite must reach the next line.
local function renderedFall(screen,g)
    mouse(screen,"press",404,556)
    screen:point(404,276)
    screen:update(math.pi/6)
    local _,_,held = carriedPiece(screen,g)
    mouse(screen,"release",404,276)
    local lowest,compressed,extended = held.y,false,false
    for _=1,21 do
        screen:update(1/60)
        local _,_,piece = carriedPiece(screen,g)
        lowest = math.max(lowest,piece.y)
        local shape = piece.deform
        if shape[2]~=1 then
            assert(piece.y==324 and shape[4]==8 and piece.transform[4]==0)
            local feet = shape[4]+(8-shape[4])*shape[2]
            assert(piece.y+feet*4==356)
            assert(piece.radius*piece.scale*16/piece.transform[1]==4)
            compressed = compressed or shape[1]>1 and shape[2]<1
            extended = extended or shape[1]<1 and shape[2]>1
        end
    end
    assert(compressed and extended and lowest-held.y>=48 and lowest+32==356)
    screen:update(1)
    assert(not screen.input.flight)
end

local function feet(screen,g,scale)
    local _,_,piece = carriedPiece(screen,g)
    local pitch = piece.radius*16*piece.scale/piece.transform[1]
    return (piece.y+8*pitch*scale)*g.dpi,piece.deform
end

local function scaledContact(screen,g,width,height,density)
    local dimensions,dpi = g.getDimensions,g.dpi
    local drop,impact = feel.fall:options(),feel.impact:options()
    local duration = drop.duration/drop.speed
    local compression = impact.duration/impact.speed*(impact.compress+impact.pause/2)
    local scale = width/1000
    local x,top = 404*scale,(height-720*scale)/2+36*scale
    g.getDimensions = function() return width,height end
    g.dpi = density
    for _,mode in ipairs({"native","fine","screen"}) do
        screen.input.pixelMode = mode
        screen:draw()
        mouse(screen,"press",x,top+520*scale)
        screen:point(x,top+240*scale)
        screen:update(math.pi/6)
        mouse(screen,"release",x,top+240*scale)
        local boundary = math.floor((top+320*scale)*g.dpi+.5)
        screen:update(duration*.9999)
        assert(feet(screen,g,scale)<=boundary+1e-6,mode)
        screen:update(duration*.0001+compression)
        local foot,deform = feet(screen,g,scale)
        assert(deform[2]<1 and deform[4]==8)
        assert(math.abs(foot-boundary)<1e-6,mode)
        screen:update(1)
    end
    g.getDimensions,g.dpi = dimensions,dpi
    screen.input.pixelMode = "native"
    screen:draw()
end

local function modes(screen,g)
    for i,name in ipairs({"native","fine","screen"}) do
        assert(screen.input.pixelMode==name)
        snapped(screen,g,4/2^(i-1))
        renderedFall(screen,g)
        screen:press(404,556)
        screen:press(950,318)
        assert(screen.input.move.selected==B.id("e2"))
        screen:cancel()
    end
    assert(screen.input.pixelMode=="native")
end

return function(screen,g)
    local input = screen.input
    local decision = input.match.decision
    input:activate("animations")
    swing(screen,g)
    modes(screen,g)
    interruptions(screen,g)
    scaledContact(screen,g,873,679,2)
    scaledContact(screen,g,1270,932,2)
    assert(input.match.decision==decision and not input.animations)
    input:activate("animations")
end
