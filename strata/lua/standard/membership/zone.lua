-- Derive ordered edits from the declared membership. The enclosing rule
-- supplies authority, visibility of the result and any game-specific facts.
local a=require("lua.author")
local C=require("lua.standard.collections")
local storage=require("lua.standard.membership.operations").storage
local Zone={
    define=require("lua.standard.membership.define").zone,
    populate=require("lua.standard.membership.grid").populate,
    field=require("lua.standard.membership.field"),
}

function Zone.shuffle(zone,owner)
    local field=storage(zone)
    local items=zone.members and zone.members(owner) or a.get(owner,field)
    return a.set(owner,field,a.shuffle(items))
end

function Zone.reorder(zone,owner,chooser)
    return a.when(true,C.reorder(owner,storage(zone),chooser))
end

-- An optional split redistributes existing members of one owner's lists.
-- Changes of domain, placement or owner need a separate admission decision.
local function destination(zone,source,spec)
    local target=spec.destination
    if not target then
        assert(spec.count==nil,"missing destination")
        return
    end
    local field=storage(target)
    assert(spec.count~=nil,"missing transfer count")
    assert(not zone.grid and not target.grid,"split requires lists without grid placement")
    assert(zone.owner==target.owner and zone.accepts==target.accepts,"split requires matching owner and member types")
    assert(zone.name~=target.name and field~=source,"split requires distinct zones")
    return field
end

-- Capture the proposed order once. Its distinct members must be exactly
-- the current prefix of that length. The suffix never enters a choice.
function Zone.reorderPrefix(zone,owner,ordered,spec)
    spec=spec or {}
    local source=storage(zone)
    local target=destination(zone,source,spec)
    local subject,order,n=a.var("prefix.owner"),a.var("prefix.order"),a.var("prefix.count")
    local items=a.get(subject,source)
    local size=a.count(order)
    local steps={
        a.let("prefix.owner",owner),a.let("prefix.order",ordered),a.let("prefix.count",spec.count or 0),
        a.require_available(a.between(n,0,size),spec.invalidCount or "invalid transfer count"),
        a.require_available(a.eq(size,a.count(a.unique(order))),spec.duplicate or "duplicate member"),
        a.require_available(C.subset(order,a.take(items,size)),spec.invalidOrder or "expected current prefix"),
    }
    local remaining=order
    if target then
        local member=a.var("prefix.member")
        steps[#steps+1]=a.require_available(a.negate(a.lt(spec.destination.capacity,
            a.add(a.count(a.get(subject,target)),n))),"destination full")
        steps[#steps+1]=a.each(a.take(order,n),"prefix.member",{C.transfer(subject,source,subject,target,member)})
        remaining=a.filter(order,"prefix.member",a.has_member(source,subject,member))
    end
    steps[#steps+1]=a.set(subject,source,a.union(remaining,items))
    return a.when(true,steps)
end

return require("lua.authoring.arguments").exports("S.Zone.",Zone)
