-- Opt an ordered field into native membership checks without introducing gameplay verbs.
return function(name,spec)
    local capacity=spec.capacity or 0
    assert(capacity>=0 and capacity<=65536 and capacity%1==0,"invalid capacity")
    assert(spec.exclusive~="","empty exclusion group")
    return {name,"list",0,membership={exclusive=spec.exclusive,capacity=capacity}}
end
