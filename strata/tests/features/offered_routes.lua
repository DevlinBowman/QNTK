-- A hidden prerequisite can refuse an attempt, but may not change discovery, expansion or forecasts.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local bind=require("lua.viewer")
local function attempt(flag,mixed)
    local s=S.open(arg[1],{
        entities={{id=1},{id=2,eligible=flag}},fields={{"eligible","bool",false}},expose={eligible="self"},
        definitions={
            D.query("Public","","bool",true),D.query("Closed","","bool",false),
            D.command("Try","",{a.guard(a.get(a.ref(2),"eligible"),"private")}),
        },
    })
    local saved=s:save()
    local function children()
        return {{command="Try"},{command="Try",offer={query="Public"},preview=true,reportTakeback=true},
            {command="Try",offer={query="Closed"}}}
    end
    local surface={fields={},feedback={Try={Try={private="leak"}}},candidates=function()
        return {{command="Try",offer=mixed,expand=children,direct=true}}
    end}
    if mixed then surface.disclosure="legal" end
    local endpoint=bind(s,1,surface)
    local page=endpoint{kind="view",version=1}
    assert(#page.routes==1 and #page.blocked==0)
    local message={kind="choices",version=1,revision=0,route=page.routes[1].route}
    local leaf=endpoint(message)
    assert(#leaf.routes==2 and #leaf.blocked==0 and not leaf.routes[1].takeback)
    message.kind="preview"
    for _,route in ipairs({page.routes[1],leaf.routes[1],leaf.routes[2]}) do
        assert(route.preview==false)
        message.route=route.route
        local result,why=endpoint(message)
        assert(not result and why=="preview unavailable" and not route.outcome)
    end
    assert(s:save()==saved and s:lookup_stats().evaluated==2)
    message.kind,message.id="submit","one"
    local result,why=endpoint(message)
    if flag then assert(result and result.revision==1 and endpoint(message).revision==1)
    else
        assert(not result and why=="unavailable" and s:save()==saved)
        assert(s:diagnostic().code=="rule.refused")
    end
    return message.route:match("^v%d+/(.*)$")
end
for _,mixed in ipairs({true,false}) do
    local policy=mixed or nil
    assert(attempt(false,policy)==attempt(true,policy))
end
