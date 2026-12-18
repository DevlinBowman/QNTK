-- Build a replaceable decision list from Forma's existing control kit. Only
-- this optional module imports Forma. Drawing never reads or advances a game.
local F = require("forma")
local Menu = require("porta.client.decisions.menu")
local lifetime = require("porta.forma.lifetime")

local function label(row)
    local data = type(row.data) == "table" and row.data or {}
    local text = data.name or row.name or tostring(row.value)
    if data.method then return text .. " (" .. data.method .. ")" end
    if row.answer and not data.name and row.value ~= nil and text ~= tostring(row.value) then
        return text .. " " .. tostring(row.value)
    end
    return text
end

local function caption(options, kind, row)
    if kind == "back" then return "Back" end
    local text = options.label and options.label(row) or label(row)
    if kind == "preview" then return "Preview " .. text end
    if kind == "expand" then return text .. "…" end
    return text
end

local function number(kit, add, id, request, choose)
    local field = kit:numberfield { id = id, min = request.min, max = request.max, value = request.min,
        validate = function(s) return s:match("^%-?%d*$") ~= nil end }
    add(field)
    add(kit:button { id = id .. "-submit", label = request.name, clicked = function()
        local n = tonumber(field.editor:value())
        if n and n >= request.min and n <= request.max and n % 1 == 0 then choose(n) end
    end })
end

local function populate(kit, menu, options, reason, guard, add)
    local n = 0
    if reason then add(kit:badge { text = tostring(reason) }) end
    if reason == "disconnected" then return end
    if menu.client:pending() then
        add(kit:button { id = "retry", label = "Retry", clicked = guard(function()
            menu:submit(menu.client.retry, menu.client)
        end) })
        return
    end
    menu:options(function(kind, row, action)
        local invoke = guard(action)
        n = n + 1
        local id = "choice-" .. n
        local custom = options.control and options.control(kind, row, invoke, id)
        if custom then return add(custom) end
        if kind == "number" then return number(kit, add, id, row, invoke) end
        add(kit:button { id = id, label = caption(options, kind, row), clicked = invoke })
    end)
    if n == 0 and not reason then add(kit:badge { text = options.waiting or "Waiting" }) end
end

return function(options)
    local kit = options.kit or F.controls { font = options.font }
    local widget = kit:widget("decisions", options, F.column { keyed = true, gap = options.gap or 4 })
    local menu, serial
    local function render(reason)
        if not widget.root:alive() then return end
        serial = (serial or 0) + 1
        local issued = serial
        local function guard(action)
            return function(...)
                if issued ~= serial or not widget.root:alive() or not menu.stack then return end
                return action(...)
            end
        end
        local controls, bodies = {}, {}
        local function key(i) return "page-" .. serial .. "-" .. i end
        populate(kit, menu, options, reason, guard, function(control)
            controls[#controls + 1] = control
            bodies[#bodies + 1] = F.key(key(#controls), control.body)
        end)
        widget.root:reconcile(bodies)
        for i, control in ipairs(controls) do control:bind(widget.root:item(key(i))) end
    end
    menu = Menu(options, render)
    local track = lifetime(widget, menu, options.ui)
    function widget:refresh() menu:refresh() end
    function widget:input(ui)
        track(ui)
        return kit:input(ui)
    end
    return widget
end
