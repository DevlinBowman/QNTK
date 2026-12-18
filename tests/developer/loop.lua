-- Exercise repeated visual playback over the companion connection while
-- keeping the original match and the source visit under observation.
return function(screen,match,peer,state)
    local before,decision = match.session:save(),match.decision
    local function request(op,path,value)
        assert(peer:send {revision=state.revision,op=op,path=path,value=value})
        love.update(0)
        local view = assert(peer:poll()[1])
        assert(not view.message or op=="reset",view.message)
        return view
    end
    assert(state.preview=="idle" and request("loop").preview=="waiting")
    screen:pointer("mouse","mouse",1,"press",404,556)
    screen:point(324,556)
    love.update(math.pi/6)
    screen:pointer("mouse","mouse",1,"release",324,556)
    love.update(0)
    assert(peer:poll()[1].preview=="looping")
    local first = assert(screen.input.flight)
    local x,y = first.visual:presented("x"),first.visual:presented("y")
    local function pass(previous,height)
        local apex = .12+.115+.34+.028*math.sqrt(80^2+8^2)/80+.05
        love.update(apex)
        assert(520-first.visual:presented("y")==height)
        love.update(.2)
        love.draw()
        local nextFlight = assert(screen.input.flight)
        assert(previous.run:status()=="finished" and nextFlight.run~=previous.run)
        assert(first.visual:presented("x")==x and first.visual:presented("y")==y)
        return nextFlight
    end
    local edit = request("set","landing.height",12)
    assert(edit.applied.value==12 and edit.preview=="looping")
    local second = pass(first,6)
    request("reset","landing.height")
    local third = pass(second,12)
    pass(third,6)
    assert(request("loop").preview=="ready")
    love.update(1)
    assert(not screen.input.flight)
    assert(request("loop").preview=="looping" and screen.input.flight)
    assert(match.session:save()==before and match.decision==decision)
    print("Loop passed: one drop, same pose, next-pass edits 6 -> 12 -> 6, stop, replay and unchanged match")
end
