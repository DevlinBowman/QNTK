-- Reordering a collection may be corrected privately. Changing its contents
-- or crossing an unrelated command must leave the accepted branch intact.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")

local function open(lib)
    local sort=S.Takeback.scope("Sorting",{
        commands={"Arrange","Replace","Roll","Remember"},
        changes={{subject=a.actor(),orders={"hand"},fields={"first"}}},
    })
    local function hand(left,right)
        return a.set(a.actor(),"hand",a.list(a.ref(left),a.ref(right)))
    end
    return Session.open(lib,S.compose({
        entities={{id=1},{id=2},{id=3}},
        fields={{"hand","list",0},{"first","ref",2}},
        definitions={
            D.command("Prepare","",{hand(2,3)}),
            D.command("Arrange","",{hand(3,2)}),
            D.command("Replace","",{hand(3,3)}),
            D.command("Roll","",{a.let("roll",a.sample(1,6)),hand(3,2)}),
            D.command("UndoRoll","",{sort:undo("Roll")}),
            D.command("Remember","",{
                a.set(a.actor(),"first",a.nth(a.get(a.actor(),"hand"),1)),
            }),
            D.command("Pass","",{}),
            D.command("Undo","",{sort:undo("Arrange")}),
            D.command("UndoReplace","",{sort:undo("Replace")}),
            D.query("Cards","","list",a.get(a.actor(),"hand")),
        },
    },sort))
end

local function closed(s,actor,command)
    local saved=s:save()
    local decision=s:probe(actor,{{command=command}})[1]
    assert(decision.status=="blocked" and decision.reason=="outside takeback scope")
    assert(not s:submit(actor,command,{}) and s:save()==saved)
end

return function(lib)
    local s=open(lib)
    closed(s,1,"Undo")
    assert(s:submit(1,"Prepare",{}) and s:submit(1,"Arrange",{}))
    closed(s,2,"Undo")
    local saved=s:save()
    assert(s:probe(1,{{command="Undo"}})[1].takeback and s:save()==saved)
    -- Remember is inside the scope but depends on the order. Replaying
    -- it with a different result would silently rewrite a later decision.
    local dependent=s:fork()
    assert(dependent:submit(1,"Remember",{}) and dependent:get(1,"first")==3)
    closed(dependent,1,"Undo")
    local barrier=s:fork()
    assert(barrier:submit(1,"Pass",{}))
    closed(barrier,1,"Undo")
    assert(s:submit(1,"Undo",{}) and table.concat(s:query_items(1,"Cards",{}),",")=="2,3")
    closed(s,1,"Undo")
    local chance=s:fork()
    assert(chance:submit(1,"Roll",{}))
    closed(chance,1,"UndoRoll")
    assert(s:submit(1,"Replace",{}))
    closed(s,1,"UndoReplace")
    assert(s:save()==s:replay():save())
end
