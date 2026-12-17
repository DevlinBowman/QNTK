-- Exercise default translation for native typed fields, lists, queries and offered choices.
-- A hidden interval or a fresh binding must end all authority from earlier messages.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local bind=require("lua.viewer")
local one,subject=a.ref(1),a.ref(97)
local s=S.open(arg[1],{entities={{id=1},{id=2},{id=97}},
    fields={{"visible","list",0},{"unit","ref",97}},expose={visible="*",unit="*"},
    definitions={
        D.command("Reveal","",{a.set(one,"visible",a.list(subject))}),
        D.command("Hide","",{a.set(one,"visible",a.empty())}),
        D.command("Pick","",{a.let("target",a.choose("pick",one,a.get(one,"visible")))}),
        D.query("Rows","","list",a.get(one,"visible")),
    }})
local fields={{key="units",field="visible",entity=1},{key="rows",query="Rows",fields={"unit"}}}
local surface={disclosure="legal",fields=fields,preview=fields,candidates=function()
    return {{command="Pick"},{command="Hide"},{command="Reveal"}}
end}
local read={version=1,kind="view"}
local x,y=bind(s,1,surface),bind(s,2,surface)
assert(s:submit(1,"Reveal",{}))
local v=x(read)
local id=v.view.units[1]
assert(type(id)=="string" and v.view.rows[1].id==id and v.view.rows[1].unit==id)
local route=v.routes[1].route
assert(y(read).view.units[1]~=id and not y{kind="submit",version=1,id="1",revision=1,route=route})
local preview=x{kind="preview",version=1,revision=1,route=route}
assert(preview.view.units[1]==id)
assert(x{kind="submit",version=1,id="1",revision=1,route=route})
local q=x(read).request
assert(q.choices[1]==id and not y(read).request)
local answer={kind="submit",version=1,revision=2,answer=q.id,id="2",value=97}
assert(not x(answer))
answer.value=id
local restored=bind(s:restore(s:save()),1,surface)
assert(restored(read).request.choices[1]~=id and not restored(answer))
assert(x(answer).revision==3 and x(answer).revision==3)
assert(s:submit(1,"Hide",{}) and #x(read).view.units==0)
assert(s:submit(1,"Reveal",{}) and x(read).view.units[1]~=id)
