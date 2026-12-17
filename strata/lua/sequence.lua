-- Reject gaps and named keys before an ordered declaration list can silently lose entries to ipairs.
return function(items,label,expected)
    assert(type(items)=="table","expected a list of "..label)
    local count=0
    for key in next,items do
        if type(key)~="number" or key<1 or key%1~=0 then
            error("expected a list of "..label..", unexpected key "..tostring(key),2)
        end
        count=count+1
    end
    for i=1,expected or count do
        if rawget(items,i)==nil then error("expected a list of "..label.." with an entry at "..i,2) end
    end
    return items
end
