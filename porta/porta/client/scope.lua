-- Limit an existing local session to its advertised UI operations. Revoke
-- retained callables together when the application leaves the session.
return function(source, names)
    local client = {}
    for _, name in ipairs(names) do
        if type(source[name]) == "function" then
            client[name] = function(...)
                if not source then return nil, "closed" end
                return source[name](...)
            end
        end
    end
    function client.close()
        local owner = source
        source = nil
        if owner and owner.close then owner.close() end
    end
    return client
end
