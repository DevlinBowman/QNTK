-- Forward physical events without interpreting game objects. LÖVE emits
-- synthetic mouse events for touch, so only the original contact enters.
local function pointers(love,current)
    function love.mousefocus(active)
        if not active and current() then current():leave() end
    end

    function love.mousemoved(x,y,dx,dy,touch)
        if not touch and current() and (dx~=0 or dy~=0) then current():point(x,y) end
    end

    function love.mousepressed(x,y,button,touch)
        if not touch and current() then current():pointer("mouse","mouse",button,"press",x,y) end
    end

    function love.mousereleased(x,y,button,touch)
        if not touch and current() then current():pointer("mouse","mouse",button,"release",x,y) end
    end

    for name,phase in pairs({touchpressed="press",touchmoved="move",touchreleased="release"}) do
        love[name] = function(id,x,y)
            if current() then current():pointer("touch",id,"contact",phase,x,y) end
        end
    end

end

return function(love,current)
    local function router()
        local screen = current()
        return screen and screen.router
    end

    function love.update(dt)
        local screen = current()
        if screen then screen:update(dt) end
    end

    function love.focus(active)
        if router() then router():focusChanged(active) end
    end

    pointers(love,current)

    function love.keypressed(key,_,repeating)
        if repeating or not router() then return end
        local shift = key=="tab" and love.keyboard and love.keyboard.isDown("lshift","rshift")
        router():press("keyboard","keyboard",key,shift)
    end

    function love.keyreleased(key)
        if router() then router():release("keyboard",key) end
    end

    function love.gamepadpressed(pad,key)
        if router() then router():press("gamepad",pad,key) end
    end

    function love.gamepadreleased(pad,key)
        if router() then router():release(pad,key) end
    end

    function love.gamepadaxis(pad,axis,value)
        if router() then router():axis(pad,axis,value) end
    end

    function love.joystickremoved(pad)
        if router() then router():remove(pad) end
    end
end
