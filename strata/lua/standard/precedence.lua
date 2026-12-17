-- Both substitutions and permission alternatives must have an unambiguous winner,
-- independent of installation order or Lua table iteration.
return function(ordered,entry)
    local order=entry.priority
    assert(type(order)=="number" and order%1==0,"expected integer priority for "..entry.name)
    for _,prior in ipairs(ordered) do
        assert(prior.name~=entry.name,"duplicate rule "..entry.name)
        assert(prior.priority~=order,"ambiguous priority for "..entry.name)
    end
    ordered[#ordered+1]=entry
    table.sort(ordered,function(x,y) return x.priority<y.priority end)
end
