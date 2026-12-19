-- Drive real half-size pointer events and inspect the player-owned visual.
-- Empty ranks, off-center grips and occupied cells use the same grid lines.
local B = require("ui.coordinates")
local Pickup = require("ui.pickup")
local feel = require("ui.motion.profile")

local function near(a,b)
    assert(math.abs(a-b)<1e-6,tostring(a).." differs from "..tostring(b))
end

local function drop(input,x,y,grip)
    love.mousepressed(202,grip or 298,1)
    love.mousemoved(x,y,x-202,y-(grip or 298))
    love.update(math.pi/6)
    love.mousereleased(x,y,1)
    local flight = assert(input.flight)
    assert(flight.source==B.id("e2") and Pickup.current(input)==flight.source)
    assert(not input.pickup and not input.move.selected)
    return flight.visual,flight.run
end

local function fall(piece,line)
    local x,y = piece:presented("x"),piece:presented("y")
    local hit = line-32
    assert(hit>y)
    local drop = feel.fall:options()
    local duration = drop.duration/drop.speed
    love.update(duration*.5)
    near(piece:presented("x"),x)
    near(piece:presented("y"),y+(hit-y)*drop.ease(.5))
    love.draw()
    love.update(duration*.5)
    near(piece:presented("x"),x)
    near(piece:presented("y")+32,line)
    near(piece:presented("angle"),0)
    near(piece:presented("scale"),1)
    love.draw()
    local impact = feel.impact:options()
    local seconds = impact.duration/impact.speed
    love.update(seconds*.33)
    assert(piece:presented("scaleY")<1 and piece:presented("scaleX")>1)
    near(piece:presented("pivotY"),1)
    near(piece:presented("angle"),0)
    love.draw()
    love.update(seconds*.43)
    assert(piece:presented("scaleY")>1 and piece:presented("scaleX")<1)
    love.update(seconds*.24)
    near(piece:presented("scaleY"),1)
    near(piece:presented("y")+32,line)
end

local function between(input)
    -- A centered grab straddles e6/e5. The feet have already crossed
    -- y=240, including when the pointer is one logical unit above it.
    for _,y in ipairs({157.5,158,158.5,159.5}) do
        local piece,run = drop(input,202,y)
        -- The pickup has a three-unit lift plus residual spring travel.
        assert(math.abs(piece:presented("y")-240)<5)
        fall(piece,320)
        love.update(1)
        assert(run:status()=="finished" and not input.flight)
    end
    -- Same pointer, different grips. Only the lower grip leaves the
    -- pawn's feet above the boundary at y=240.
    fall(drop(input,202,140,286),320)
    love.update(1)
    fall(drop(input,202,140,310),240)
    love.update(1)
end

local function miss(input)
    local decision = input.match.decision
    local piece,run = drop(input,162,298)
    fall(piece,560)
    local travel = .34+.028*math.sqrt(80^2+8^2)/80
    love.update(travel*.5)
    love.draw()
    near(piece:presented("angle"),math.pi)
    assert(piece:presented("y")<520)
    love.update(travel*.5+.05)
    near(piece:presented("angle"),0)
    near(piece:presented("x"),360)
    near(piece:presented("y"),514)
    love.update(.1)
    love.draw()
    assert(run:status()=="finished" and not input.flight and not Pickup.current(input))
    near(piece:presented("y"),520)
    assert(input.match.decision==decision and #input.match.view.moves==0)
    assert(input.match.view.board[B.id("e2")]==B.pawn and input.match.view.board[B.id("d2")]==B.pawn)
end

local function interrupt(input)
    love.touchpressed(9,202,298)
    love.touchreleased(9,202,178)
    local flight = assert(input.flight)
    local run = flight.run
    local drop,impact = feel.fall:options(),feel.impact:options()
    love.update(drop.duration/drop.speed+.33*impact.duration/impact.speed)
    assert(flight.visual:presented("scaleY")<1)
    love.touchpressed(10,162,298)
    love.touchmoved(10,162,258)
    assert(input.pickup and not input.flight and run:status()=="cancelled")
    near(flight.visual:presented("scaleX"),1)
    near(flight.visual:presented("scaleY"),1)
    love.focus(false)
    love.touchreleased(10,162,258)
    love.focus(true)
    assert(not input.flight and not input.pickup)
    love.draw()
end

return function(input)
    between(input)
    miss(input)
    interrupt(input)
end
