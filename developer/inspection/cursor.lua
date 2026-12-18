-- Keep independent tab locations. A link into a different tree records
-- its origin on the destination's Back stack so the round trip is exact.
local Cursor = {}
Cursor.__index = Cursor

function Cursor.new()
    return setmetatable({path={},offset=0,scroll=0,past={},future={}},Cursor)
end

local function copy(path)
    local result = {}
    for i,key in ipairs(path) do result[i]=key end
    return result
end

local function remember(browser,stack)
    local cursor = browser.cursors[browser.tab]
    if #stack==64 then table.remove(stack,1) end
    stack[#stack+1] = {tab=browser.tab,path=copy(cursor.path),node=cursor.node,offset=cursor.offset,
        branch=cursor.branch,scroll=cursor.scroll}
end

local function restore(browser,from,to)
    local entry = table.remove(from)
    if not entry then return end
    local cursor = browser.cursors[entry.tab]
    remember(browser,cursor[to])
    browser.tab = entry.tab
    cursor.scroll = entry.scroll
    cursor.path,cursor.node,cursor.offset,cursor.branch = entry.path,entry.node,entry.offset,entry.branch
end

local function visit(browser,tab,link)
    local target = browser.cursors[tab]
    remember(browser,target.past)
    browser.tab = tab
    target.future,target.offset,target.scroll = {},0,0
    if link.route then
        target.path = copy(link.route)
    elseif link.object then
        target.path = {"Objects",link.object}
    elseif link.path then
        target.node = link.path
    else
        target.path[#target.path+1] = link.key
    end
end

function Cursor.move(browser,op,link)
    local cursor = browser.cursors[browser.tab]
    if op=="history" then return restore(browser,cursor.past,"future") end
    if op=="forward" then return restore(browser,cursor.future,"past") end
    local steps = browser.steps
    if op=="root" then link=steps[1] end
    if op=="back" then link=steps[#steps-1] end
    if not link then return end
    local tab = link.tab or link.object and "strata" or link.path and "ui" or browser.tab
    visit(browser,tab,link)
end

return Cursor
