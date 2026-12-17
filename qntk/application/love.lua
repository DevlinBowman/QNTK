-- Install desktop callbacks only on an explicit run request. The application
-- owns its LÖVE identity and supplies a game declaration and screen factory.
local love = assert(rawget(_G,"love"),"QNTK desktop controls require the LÖVE runtime")
local function location(game)
    if not game.save then return end
    assert(love.filesystem.createDirectory("matches"),"cannot create match directory")
    return love.filesystem.getSaveDirectory().."/matches"
end

local function start(app,open,mount)
    if app.background then love.graphics.setBackgroundColor(app.background) end
    local match,code,detail = open(app.game,{location=location(app.game)})
    if not match then
        local save = app.game.save
        local name = save and (save.name.." ("..save.format..")") or "match"
        error("Cannot open "..name.." ["..tostring(code).."] "..(detail or "Load failed"),0)
    end
    local ok,screen = pcall(function() return mount(app.screen(match:controls())) end)
    if not ok then
        match:close()
        error(screen,0)
    end
    return match,screen
end

return function(app,open,mount)
    local match,screen
    function love.load() match,screen = start(app,open,mount) end
    function love.draw() screen:draw() end
    function love.mousemoved(x,y) screen:point(x,y) end
    function love.mousefocus(focused)
        if not focused and screen then screen:leave() end
    end
    function love.mousepressed(x,y,button)
        if button==1 then screen:press(x,y) end
    end
    function love.keypressed(key)
        if key=="escape" then screen:cancel() end
    end
    function love.quit()
        if screen then screen:close() end
        if match then match:close() end
        screen,match = nil,nil
    end
end
