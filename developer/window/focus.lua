-- Use presented Forma targets after scrolling or resizing. Hover sends
-- only an issued group number and never takes keyboard focus or edits state.
local Focus = {}

local function group(page,x,y)
    if not x or not page.live then return end
    local key = page.ui:hit(x,y,"action")
    if not key then return end
    local index = tonumber(key:match("^browse:(%d+)$"))
    if index then return page.live.rows[index].group end
    index = tonumber(key:match("^branch:(%d+)$"))
    if index then return page.live.branches[index] end
end

local function mark(button,selected)
    if button.highlight==selected then return end
    button.highlight=selected
    button.root:set("selected",selected)
end

function Focus.paint(page,hot)
    local live = page.live
    if not live or live.tab=="motion" then return end
    local first
    for i,button in ipairs(page.branchButtons) do
        mark(button,hot~=nil and live.branches[i]==hot)
    end
    for i,button in pairs(page.rowButtons) do
        local active = hot~=nil and live.rows[i].group==hot
        mark(button,active)
        if active and (not first or first>i) then first=i end
    end
    if not live.hot and page.beforeHover then
        page.list.controller:to(page.beforeHover)
        page.beforeHover=nil
    end
    if first and live.hot and page.revealed~=live.hot then
        page.beforeHover = page.beforeHover or page.list.root:property("offset")
        page.list.controller:reveal_visit(page.rowButtons[first].root)
    end
    page.revealed=live.hot
end

function Focus.track(page,x,y)
    local live = page.live
    if not live or page.redraw or live.tab=="motion" then return end
    local hover = group(page,x,y)
    page.hover=hover
    if not page.view.inspect.frames then page.sent=nil; return end
    if page.sent==hover and (not hover or page.sentVersion==live.version) then return end
    page.sent,page.sentVersion = hover,live.version
    page.transmit {op="hover",revision=page.view.revision,epoch=live.epoch,
        path=hover or 0,value=live.version}
end

return Focus
