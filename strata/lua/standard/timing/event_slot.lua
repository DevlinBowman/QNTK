-- Ask for an occurrence using a frozen offer, then recheck both the
-- accepting operation and the chosen event when the conversation resumes.
local a=require("lua.author")
local selection=require("lua.standard.selection.work")

return function(spec,slot,work,viable,targets,read)
    local pool,current=a.var(slot.name..".events"),a.var(slot.name..".accepted")
    local controller=a.owner_at(work)
    local chooser=a.var(slot.name..".chooser")
    local steps=selection.pick(slot.name,{
        prompt=slot.name,chooser=chooser,pool=pool,work=work,
        current=function() return a.matching_at(work,spec.proc) end,
        matches=function(item) return slot.accepts(item,targets,controller,read) end,
        apply=function(item)
            return {a.assign(slot.name..".accepted",true),a.retarget_at(work,spec.proc,slot.name,item)}
        end,
    })
    return a.when(viable,{
        a.let(slot.name..".chooser",slot.chooser or spec.chooser or controller),
        a.let(slot.name..".events",slot.items(work,targets,controller,read)),
        a.let(slot.name..".accepted",false),
        a.when(a.lt(0,a.count(pool)),steps),
        a.when(a.negate(current),{
            a.report_choice(chooser,1,a.count(pool),spec.policy or "cancel"),
            a.assign("timing.viable",false),
        }),
    })
end
