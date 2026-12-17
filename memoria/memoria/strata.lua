-- Pass the existing Strata streaming checkpoint API through a named record.
-- The caller retains the live session until it accepts the restored replacement.
return function(store, key)
    local checkpoint = {}
    function checkpoint:save(session)
        return store:save_from(key, function(write) return session:save_to(write) end)
    end
    function checkpoint:load(session)
        return store:load_into(key, function(read, size) return session:restore_from(read, size) end)
    end
    function checkpoint:backup()
        return store:backup(key)
    end
    function checkpoint:restore(archive, fresh)
        local restored
        local info, issue = store:restore_checked(key, archive, function(read, size)
            restored = fresh:restore_from(read, size)
            return restored
        end)
        if not info then return nil, issue end
        return restored, info
    end
    return checkpoint
end
