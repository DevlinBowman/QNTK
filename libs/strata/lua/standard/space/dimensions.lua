-- Keep the same coordinate and cell-number limits for abstract grids and
-- grids with addressable cell identities.
return function(shape)
    local w,h=shape.width,shape.height
    assert(w>0 and h>0 and w%1==0 and h%1==0 and w*h<=2147483647,"invalid grid dimensions")
    return w,h
end
