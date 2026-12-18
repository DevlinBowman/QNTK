-- Reject values a native C string would silently truncate before comparison.
return function(value)
    assert(type(value)=="string" and not value:find("\0",1,true),"expected a string without NUL")
    return value
end
