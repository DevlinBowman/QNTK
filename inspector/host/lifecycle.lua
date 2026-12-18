-- Run the optional companion beside an ordinary qntk.run application.
-- Losing the companion retires its channel and leaves game callbacks intact.
local Process = require("inspector.connection.process")
local placement = require("inspector.connection.placement")
local Session = require("inspector.host.session")
local Preview = require("inspector.host.preview")
local presets = require("inspector.host.presets")
local Host = {}
Host.__index = Host

function Host:close()
    if self.child then Process.stop(self.child) end
    self.child,self.opening = nil,nil
    self.session.picking = false
    local source = self.session.browser.source
    if source and source.configuration then source.configuration:close() end
    self.session.browser:reset()
    self.session:stopPreview()
end

function Host:send(view)
    local sent,why = self.child.channel:send(view)
    if not sent then
        print("QNTK inspector window: "..why)
        self:close()
    end
end

function Host:toggle()
    if self.child and Process.running(self.child) then return self:close() end
    local child,why = Process.start {source=self.source,placement=placement(love.window,love.graphics)}
    if not child then print("QNTK inspector window: "..why); return end
    self.child,self.opening = child,0
    self:send(self.session:view())
end

local function disconnect(self)
    if self.opening then print("QNTK inspector window did not finish opening") end
    self:close()
end

function Host:update(dt)
    if not self.child then return end
    self.elapsed = (self.elapsed or 0)+dt
    if not Process.running(self.child) then return disconnect(self) end
    local batch = self.child.channel:poll()
    if not batch then return disconnect(self) end
    local view,serial
    for _,request in ipairs(batch) do
        if request.op=="ready" then self.opening=nil
        elseif request.op=="scroll" then
            if request.revision==self.session.revision then self.session.browser:scroll(request) end
        elseif request.op=="hover" then
            if request.revision==self.session.revision then self.session.browser:hover(request) end
        else
            view,serial = self.session:request(request),request.serial
        end
    end
    if self.opening then
        self.opening = self.opening+dt
        if self.opening>=5 then return disconnect(self) end
    end
    view = self.session:update() or view
    if view then
        view.serial = serial
        self:send(view)
    end
end

function Host:mount(mount,layout,profile,source)
    local screen,preview = Preview.mount(mount,layout,profile)
    self.session = Session.new(screen,presets(love.filesystem),preview,source)
    return screen
end

local function controls(self,app)
    local press,release,key = app.mousepressed,app.mousereleased,app.keypressed
    function app.keypressed(k,scan,repeatKey)
        if k=="f1" or (k=="d" and app.keyboard.isDown("lgui","rgui")) then
            if not repeatKey then self:toggle() end
            return
        end
        if self.child and (k=="f2" or (k=="escape" and self.session.picking)) then
            if not repeatKey then self:send(self.session:togglePick()) end
            return
        end
        key(k,scan,repeatKey)
    end
    function app.mousepressed(x,y,button,touch,...)
        if self.child and not touch and button==1 and
            (self.session.picking or app.keyboard.isDown("lalt","ralt")) then
            self.consumed = true
            self:send(self.session:pick(x,y))
            return
        end
        press(x,y,button,touch,...)
    end
    function app.mousereleased(x,y,button,touch,...)
        if self.consumed and button==1 and not touch then self.consumed=nil; return end
        release(x,y,button,touch,...)
    end
end

function Host:bind(app)
    local loadGame,update,draw,quit = app.load,app.update,app.draw,app.quit
    function app.load(...)
        loadGame(...)
        self:toggle()
    end
    function app.update(dt)
        update(dt)
        self:update(dt)
    end
    function app.draw()
        draw()
        if not self.child then return end
        local browser = self.session.browser
        local ok,report = pcall(browser.draw,browser,self.session,self.elapsed or 0)
        self.elapsed = 0
        if not ok then
            print("QNTK inspection stopped: "..tostring(report))
            self:close()
        elseif report and #self.child.channel.output==0 then
            self:send({live=report})
        end
    end
    function app.quit()
        if self.session then self:close() end
        return quit()
    end
    controls(self,app)
end

return function(source) return setmetatable({source=source},Host) end
