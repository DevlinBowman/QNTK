-- Build the same sparse board for proposal and activation measurements. Group size changes only
-- the command boundary around consecutive activations, never the Ability or its state change.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local W={count=50000,width=1000}
local cell,source=a.arg("cell"),a.arg("source")

local function checks()
    return {
        a.guard(a.both(a.lt(-1,cell),a.lt(cell,W.width*W.width)),"bounds","cell"),
        a.guard(a.eq(a.count(a.lookup("position",cell)),0),"occupied","cell"),
        a.guard(a.eq(a.count(a.lookup("ward",cell)),0),"protected","cell"),
    }
end

local function rules(checked)
    local travel=checks()
    travel[#travel+1]=a.set(a.actor(),"position",cell)
    local defs={D.command("Travel","cell:int",travel)}
    if checked then
        local grant=checks()
        grant[#grant+1]=a.set(source,"ward",cell)
        grant[#grant+1]=a.emit("Placed",source,cell)
        defs[#defs+1]=D.fact("Placed","source:ref cell:int")
        defs[#defs+1]=D.export(D.procedure("Grant","source:ref cell:int",grant))
    end
    return defs
end

local function activation(defs,i,checked)
    local name="Ward."..i
    local at=(i-1)*20+1
    local subject=a.ref(W.count+i)
    if checked then
        defs[#defs+1]=D.ability(name,"source:ref",{a.invoke("Grant",source,at)})
        return a.invoke(name,subject)
    end
    defs[#defs+1]=D.ability(name,"",{},"int",at)
    return a.set(subject,"ward",a.invoke(name))
end

function W.open(library,group,checked)
    assert(W.count%group==0)
    local entities,defs,steps,names={},rules(checked),{},{}
    for i=1,W.count do
        entities[i]={id=i,position=(i-1)*20}
        entities[W.count+i]={id=W.count+i}
        steps[#steps+1]=activation(defs,i,checked)
        if i%group==0 then
            local name="Activate."..i
            names[#names+1]=name
            defs[#defs+1]=D.command(name,"",steps)
            steps={}
        end
    end
    return S.open(library,{fields={{"position","int",-1},{"ward","int",-1}},
        entities=entities,definitions=defs}),names
end

function W.run(s,names)
    local empty={}
    for i,name in ipairs(names) do assert(s:submit(1,name,empty,i-1)) end
end
return W
