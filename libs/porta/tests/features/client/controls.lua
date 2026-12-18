-- Exercise the participant contract independently of a game engine.
-- The fixture supplies only a provider, a local authority and two clients.
local Porta = require("porta")

local function controls(fixture,check)
    local host, counts = fixture()
    local client = host:client("left")
    local page = client:page()
    local calls = 0
    local ui = Porta.controls(function() return page end,function(send)
        calls = calls+1
        return send()
    end)
    assert(ui.decision==page.decision and ui.view==page.state.view)
    assert(not ui.submit and not ui.state and not ui.client and not ui.close)
    local first = ui:actions()()
    local child = ui:choices(first).routes[1]
    local play = ui.play
    assert(ui:accepts(child) and ui:canPreview(child) and ui:preview(child).count==1)
    check("stale choice",ui:play({route=child.route}))
    assert(calls==0 and counts.revision==0)
    assert(play(ui,child).revision==1 and calls==1)
    page = client:page()
    check("stale choice",play(ui,child))
    assert(not ui:canPreview(child))
    assert(ui.rows[1]==ui.routes[1] and play(ui,ui.rows[1]).revision==2 and calls==2)
    host:close()
end

local function issuedChoices(fixture,check)
    local host, counts = fixture()
    local client = host:client("left")
    local page = client:page()
    local row = page.rows[1]
    assert(page:accepts(row) and not page:accepts({route=row.route}))
    local other = client:page()
    assert(page.decision and other.decision~=page.decision and not page:accepts(other.rows[1]))
    assert(not page:accepts(host:client("right"):page().rows[1]))
    local child = assert(page:choices(row)).routes[1]
    assert(page:accepts(child))
    child.name = "Edited"
    assert(not page:accepts(child))
    check("changed choice", page:submit(child))
    check("changed choice", client:preview(child))
    check("changed choice", client:request_preview(child, function() error("unexpected preview") end))
    assert(counts.revision == 0)
    child.name = "Child"
    assert(page:submit(child) and not page:accepts(row) and not page:accepts(child))
    host:close()
end

-- A provider can offer a numeric request without a rule engine. The
-- published request id must survive edits to the display copy.
local function numeric(check)
    local function read()
        local state = {version=1,revision=0,routes={},request={id="bid"}}
        local page = {state=state,rows={},range={min=0,max=100000}}
        function page:preview(row)
            assert(row.answer=="bid")
            if row.value<0 or row.value>self.range.max then return nil, "outside range" end
            return {view={amount=row.value},revision=0}
        end
        function page:submit(row)
            local forecast, reason = self:preview(row)
            if not forecast then return nil, reason end
            return {revision=1,amount=forecast.view.amount}
        end
        return page
    end
    local host = Porta.create {provider={read=read}, players={Porta.human()}}
    local page = host:client(1):page()
    page.state.request.id = "other"
    assert(page.range.max==100000 and page:previewAnswer(42).view.amount==42)
    check("outside range",page:answer(100001))
    local ui = Porta.controls(function() return page end)
    assert(ui:previewAnswer(0,ui.decision).amount==0)
    check("stale choice",ui:answer(0,{}))
    local ok,_,receipt = ui:answer(0,ui.decision)
    assert(ok and receipt.amount==0)
    check("stale view",page:answer(42))
    host:close()
end

local session = require("tests.support.session")
controls(session.fixture, session.check)
issuedChoices(session.fixture, session.check)
numeric(session.check)
