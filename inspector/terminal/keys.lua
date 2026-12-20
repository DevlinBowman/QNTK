-- Keep typing in the filter separate from commands that can change play.
local sections = {
    s = "Standard", d = "Declarations", f = "Definitions", o = "Objects", t = "Trace",
    e = "Diagnostics", v = "Eligibility",
}

local function filter(m, code, char)
    if code == 27 then
        m:filter(m.previous)
        m.searching = false
    elseif code == 10 or code == 13 or code == 343 then
        m.searching = false
    elseif code == 8 or code == 127 or code == 263 then
        m:filter(m.page.query:sub(1, -2))
    elseif char then
        m:filter(m.page.query .. char)
    end
end

local function navigate(m, code, char)
    if code == 9 then
        m.sidebar = not m.sidebar
    elseif char == "/" then
        m.sidebar, m.searching, m.previous = false, true, m.page.query
    elseif code == 258 or char == "j" then
        m:move(1)
    elseif code == 259 or char == "k" then
        m:move(-1)
    elseif code == 262 or char == "g" then
        m:move(-math.huge)
    elseif code == 360 or char == "G" then
        m:move(math.huge)
    elseif code == 338 or code == 339 then
        m:move((code == 338 and 1 or -1) * (m.visible or 1))
    elseif code == 261 or char == "l" then
        if not m:fold(true) then m:enter() end
    elseif code == 260 or char == "h" then
        if not m:fold(false) then m:back() end
    elseif code == 10 or code == 13 or code == 343 then
        m:enter()
    elseif code == 263 or code == 8 or code == 127 or code == 27 then
        m:back()
    end
end

local function number(m, code, char)
    local answer = m.number
    if code == 27 then
        m.number = nil
    elseif code == 10 or code == 13 or code == 343 then
        if not answer.text:match("^%-?%d+$") then return end
        m.number = nil
        m:commit(false, answer)
    elseif code == 8 or code == 127 or code == 263 then
        answer.text = answer.text:sub(1, -2)
    elseif char and (char:match("%d") or char == "-" and answer.text == "") then
        answer.text = answer.text .. char
    end
end

return function(m, code)
    local char = code >= 32 and code <= 126 and string.char(code)
    if code == 3 then return true end
    if code == 410 then return end
    if m.number then return number(m, code, char) end
    if m.searching then return filter(m, code, char) end
    if char == "q" then return true end

    m.notice = nil
    if m.confirm then
        m.confirm = false
        m.reload = char == "r"
        return m.reload
    elseif m.help or m.detail then
        if code == 258 or char == "j" then
            m.scroll = m.scroll + 1
        elseif code == 259 or char == "k" then
            m.scroll = math.max(0, m.scroll - 1)
        else
            m.help, m.detail = false, false
        end
    elseif char == "?" or char == " " then
        m.help, m.detail, m.scroll = char == "?", char == " ", 0
    elseif char == "r" then
        if m.source.session and m.source.session:revision() > 0 then
            m.confirm = true
            m.notice = "Discard match?  r Reload   Esc Cancel"
        else
            m.reload = true
            return true
        end
    elseif char == "n" then
        m:prompt()
    elseif char == "x" then
        m:expand()
    elseif sections[char] then
        m:jump(sections[char])
    elseif char == "a" then
        m:choices()
    elseif char == "p" or char == "u" then
        m:commit(char == "u")
    else
        navigate(m, code, char)
    end
end
