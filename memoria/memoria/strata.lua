-- Pass the existing Strata streaming checkpoint API through a named record.
-- The caller retains the live session until it accepts the restored replacement.
local Issue = require("memoria.issue")

local function converters(session, migrations)
    if not migrations then return end
    local result = {}
    for format, migration in pairs(migrations) do
        result[format] = function(read, size, write)
            local source = migration.open():restore_from(read, size)
            local upgraded = Issue.callback(migration.convert, source, session:fork())
            return upgraded:save_to(write)
        end
    end
    return result
end

return function(store, key)
    local checkpoint = {}
    function checkpoint:save(session)
        return store:save_from(key, function(write) return session:save_to(write) end)
    end
    function checkpoint:load(session, migrations, prepare)
        local function restore(read, size, from)
            local restored = session:restore_from(read, size)
            if from and prepare then Issue.callback(prepare, restored) end
            return restored
        end
        return store:load_into(key, restore, converters(session, migrations))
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
