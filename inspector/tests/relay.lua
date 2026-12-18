-- Exercise the inspector's issued links with a live match and a separate
-- configurable opening. No trial edit can publish a move or replace a save.
local Q = require("qntk")
local Source = require("inspector.strata.source")
local Browser = require("inspector.inspection.browser")
local game = require("game")
local options = {backend=Q.memoria.memory(),library=arg[1]}
local source = Source.new()
local match = assert(source:open(Q.match,game,options))
local ui = match:controls()
local browser = Browser.new({layout={match=ui}},nil,source)
browser.tab = "strata"

local function page()
    local report = browser:sample({nodes={}},{})
    assert(report.title~="Inspection unavailable",report.rows[1] and report.rows[1].value)
    return report
end

local function field(label)
    local report = page()
    for i,row in ipairs(report.rows) do
        if row.label==label then
            return row.value,{op="browse",path=i,value=report.version,epoch=report.epoch}
        end
    end
    error("Missing "..label.." in "..report.title)
end

local function follow(...)
    for _,label in ipairs({...}) do
        local _,request = field(label)
        assert(browser:navigate(request))
    end
end

local function home()
    local report = page()
    assert(browser:navigate{op="root",epoch=report.epoch})
end

local function configuration()
    local saved,decision = match.session:save(),ui.decision
    follow("Configuration")
    local _,stale = field("Increase start")
    follow("Increase start","Decrease rate")
    browser:navigate(stale)
    assert(field("start"):find("4 · setup") and field("rate"):find("1 · argument"))
    follow("Opening","view","board","1")
    assert(field("energy")=="4")
    home()
    follow("Configuration","Opening","routes","7","projection","board","1")
    assert(field("energy")=="5")
    local editor = source.configuration
    editor:apply{setting="start",value=999}
    assert(editor.issue and editor.values.start==4 and editor.trial.view.board[1].energy==4)
    home()
    follow("Configuration","Reset")
    assert(field("start"):find("3 · setup") and not editor.issue)
    assert(match.session:save()==saved and ui.decision==decision)
    editor:close()
    home()
end

local function declaration()
    follow("Definitions","Damage","contract")
    assert(field("allowed")=="Damage.allowed")
    follow("produces")
    assert(field("1")=="Destroyed" and field("2")=="Hit")
    home()
    follow("Declarations","Action.Reactor","contract","interface","inputs","rate")
    assert(field("role")=="argument")
    home()
    follow("Declarations","Action.Reactor","usedBy","Concept.Grid","applications","systems.1","values")
    assert(field("rate")=="2")
    home()
    follow("Declarations","Concept.Grid","applications","systems.1","History")
    local label=page().rows[1].label
    assert(label:find("begin Reactor"))
    follow(label)
    assert(browser.tab=="trace" and field("Application")=="Concept.Grid / systems.1")
    follow("Members")
    local member
    for _,row in ipairs(page().rows) do
        if row.label:find("write energy") then member=row.label end
    end
    follow(assert(member),"Packet","Application","definition")
    assert(browser.tab=="strata" and field("id")=="Action.Reactor")
    home()
end

configuration()
assert(ui:play(ui.routes[7]))
declaration()
follow("Eligibility","routes","1")
assert(field("issued")=="true" and field("preview")=="true")
home()
follow("Configuration")
local _,stale = field("Increase rate")
assert(ui:play(ui.routes[3]))
browser:navigate(stale)
assert(source.configuration.values.rate==2)
home()
follow("Eligibility","answers","2","projection","losses")
assert(page().total==1)
home()
follow("Eligibility","routes","1")
assert(field("name")=="Shield")
assert(ui:play(ui.answers[2]))
local bounty = match.session:latest("Bounty")
local loss = match.session:latest("Destroyed")
assert(bounty.inputs.cause==loss.event)
match:close()
local reopened = assert(Q.match(game,options))
assert(reopened.view.board[1].energy==5 and #reopened.view.losses==1)
reopened:close()
print("Inspector declarations, retained uses, player decisions and isolated configuration passed")
