-- Supply every subset of four identities in a non-sorted order with a
-- repeated candidate for the fixed and counted matching projections.
local a=require("lua.author")
local D=require("lua.standard.definition")
local game={fields={{"members","list",0}},entities={},definitions={}}
local pools,setup={},{}
for mask=0,15 do
    local members,list={},a.empty()
    for _,id in ipairs({4,2,3,1,2}) do
        if math.floor(mask/2^(id-1))%2==1 then
            members[#members+1]=id
            list=a.append(list,a.ref(id))
        end
    end
    game.entities[mask+1]={id=mask+1}
    pools[mask+1]=members
    setup[#setup+1]=a.set(a.ref(mask+1),"members",list)
end
return {entities=game.entities,fields=game.fields,setup=D.command("Setup","",setup),pools=pools}
