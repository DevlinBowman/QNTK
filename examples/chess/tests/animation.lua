-- Verify the shared Forma clock and the independent appearance of mobile
-- and threatened pieces without disturbing the authoritative position.
local function snapshot(screen,g)
    local draw = g.draw
    local poses,targets,held = {},{},nil
    function g.draw(image,quad,...)
        local px,py,angle,sx,sy,ox,oy = ...
        if g.getShader() and ox then
            assert(not held and not g.getShader().projection)
            local x,y = g.transformPoint(px,py)
            held = {x=x,y=y,ox=ox,oy=oy,angle=angle,scale=sx,frame=quad.x,
                sheet=image.path,mobile=g.getShader().mobile,transform=g.getShader().pixelMotion,
                radius=g.getShader().outlineRadius,deform=g.getShader().deform}
        elseif g.getShader() then
            assert(not held,"carried piece should draw last")
            local transform = g.getShader().pixelMotion
            assert(not transform or transform[1]==0,"drag transform leaked to stationary sprite")
            local x,y = g.transformPoint(0,0)
            local file = math.floor((x-44)/80)
            local rank = 8-math.floor((y-36)/80)
            local id = string.char(97+file)..rank
            local shader = assert(g.getShader())
            local rows = shader.projection and targets or poses
            rows[id] = {x=quad.x,y=quad.y,mobile=shader.mobile,danger=shader.danger,
                sheet=image.path,scale=select(4,...)}
        end
        draw(image,quad,...)
    end
    screen:draw()
    g.draw = draw
    assert(not g.getShader())
    return poses,targets,held
end

local function cycle(screen,g)
    local decision = screen.input.match.decision
    for step=0,4 do
        local poses = snapshot(screen,g)
        local column = step%4
        for id,pose in pairs(poses) do
            local white = tonumber(id:sub(2,2))<=2
            assert(pose.y==(white and 0 or 16) and pose.x==16*column)
            assert(not pose.danger)
        end
        assert(poses.a2.mobile and poses.b1.mobile and not poses.a1.mobile)
        assert(not poses.a7.mobile and not poses.b8.mobile)
        if step<4 then
            screen:update(.249)
            local before = snapshot(screen,g)
            assert(before.a2.x==poses.a2.x)
            screen:update(.001)
        end
        assert(screen.input.match.decision==decision)
    end
end

local function opening(screen,g)
    cycle(screen,g)
    screen:press(564,636)
    local decision = screen.input.match.decision
    screen:update(.25)
    screen:draw()
    screen:press(950,288)
    assert(not screen.input.animations)
    local poses,targets = snapshot(screen,g)
    local knight = poses.g1
    assert(knight.sheet=="assets/Chess Pieces/knight.png")
    assert(targets.f3.sheet==knight.sheet and targets.h3.sheet==knight.sheet)
    assert(targets.f3.x==knight.x and targets.f3.y==knight.y and not targets.e3)
    screen:update(.45)
    local paused,ghosts = snapshot(screen,g)
    assert(paused.g1.x==knight.x and ghosts.f3.x==knight.x)
    screen:press(950,288)
    assert(screen.input.animations)
    screen:update(.25)
    local playing,projections = snapshot(screen,g)
    assert(playing.g1.x~=knight.x and projections.f3.x==playing.g1.x)
    assert(screen.input.match.decision==decision)
    screen:cancel()
end

local function threats(screen,g)
    local input = screen.input
    local poses = snapshot(screen,g)
    assert(poses.e4.danger and poses.e4.mobile)
    assert(poses.d5.danger and not poses.d5.mobile)
    input:activate("mobility")
    poses = snapshot(screen,g)
    assert(poses.e4.danger and not poses.e4.mobile)
    input:activate("mobility")
    input:activate("danger")
    poses = snapshot(screen,g)
    assert(not poses.e4.danger and poses.e4.mobile and not poses.d5.danger)
    input:activate("danger")
    screen:press(404,396)
    local board,targets = snapshot(screen,g)
    assert(board.d5.danger and targets.d5.sheet==board.e4.sheet)
    assert(targets.d5.scale<board.d5.scale and targets.d5.y~=board.d5.y)
    assert(targets.e5.scale==board.e4.scale)
    screen:cancel()
end

return {opening=opening,threats=threats,snapshot=snapshot}
