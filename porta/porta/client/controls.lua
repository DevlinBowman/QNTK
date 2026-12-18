-- Give a screen only the current participant's published data and scoped
-- operations. A host can wrap every commit without gaining a second input path.
local function current(read)
    local page,reason = read()
    if reason then return nil,reason end
    return page
end

local function issued(read,row)
    local page,reason = current(read)
    if not page then return nil,reason end
    if not page:accepts(row) then return nil,"stale choice" end
    return page
end

local function numeric(read,decision)
    local page,reason = current(read)
    if not page then return nil,reason end
    if decision~=nil and decision~=page.decision then return nil,"stale choice" end
    if not page.range then return nil,"no numeric range" end
    return page
end

local function preview(projected,why)
    if not projected then return nil,why end
    return projected.view,nil,projected
end

local function direct(send)
    local accepted,why = send()
    if not accepted then return nil,why end
    return true,nil,accepted
end

-- Retained methods resolve the current page at call time. No method returns
-- the page, its sender or a callable that bypasses the host's commit policy.
local function operations(read,commit)
    local api = {}
    function api:accepts(row)
        return issued(read,row)~=nil
    end
    function api:canPreview(row)
        local page = current(read)
        return page~=nil and page:canPreview(row)
    end
    function api:actions()
        local page = current(read)
        if page then return page:actions() end
        return function() end
    end
    function api:choices(row)
        local page,why = issued(read,row)
        if not page then return nil,why end
        if not row.more then return nil,"unavailable" end
        return page:choices(row)
    end
    function api:preview(row)
        local page,why = current(read)
        if not page then return nil,why end
        if not page:canPreview(row) then
            if not page:accepts(row) then return nil,"stale choice" end
            return nil,"preview unavailable"
        end
        return preview(page:preview(row))
    end
    function api:previewAnswer(value,decision)
        local page,why = numeric(read,decision)
        if not page then return nil,why end
        if page.state.request and page.state.request.preview==false then return nil,"preview unavailable" end
        return preview(page:previewAnswer(value))
    end
    function api:play(row)
        local page,why = issued(read,row)
        if not page then return nil,why end
        return commit(function() return page:submit(row) end)
    end
    function api:answer(value,decision)
        local page,why = numeric(read,decision)
        if not page then return nil,why end
        return commit(function() return page:answer(value) end)
    end
    return api
end

local published = {decision=true,answers=true,range=true,rows=true,groups=true}
local hidden = {routes=true,answers=true,rows=true}

return function(read,commit)
    return setmetatable(operations(read,commit or direct),{__index=function(_,key)
        local page,reason = read()
        if not page then return end
        if reason then
            if hidden[key] then return {} end
            if key=="range" or key=="groups" then return end
        end
        if published[key] then return page[key] end
        return page.state[key]
    end})
end
