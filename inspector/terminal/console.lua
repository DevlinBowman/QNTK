-- Let system ncurses own screen updates, resize signals and terminal cleanup.
-- No game or Inspector module needs to know about native terminal state.
local ffi = require("ffi")
ffi.cdef[[
int isatty(int);
typedef struct q_window TuiWindow;
TuiWindow *initscr(void);
int endwin(void);
int raw(void);
int noecho(void);
int keypad(TuiWindow *, bool);
int curs_set(int);
int set_escdelay(int);
int getmaxx(TuiWindow *);
int getmaxy(TuiWindow *);
int wgetch(TuiWindow *);
int werase(TuiWindow *);
void wbkgdset(TuiWindow *, unsigned int);
int wrefresh(TuiWindow *);
int wmove(TuiWindow *,int,int);
int waddnstr(TuiWindow *,const char *,int);
int wattrset(TuiWindow *,int);
int wcolor_set(TuiWindow *,short,void *);
int start_color(void);
extern int COLORS;
int init_pair(short,short,short);
]]

local Console = {}
local selectionBackground = 237
local styles = {
    -- Foreground, background, fallback foreground, emphasis, inverse.
    base = {253, 234, 7},
    dim = {246, 234, 7},
    edge = {239, 234, 6},
    accent = {86, 234, 6, true},
    link = {117, 234, 6},
    number = {222, 234, 3},
    symbol = {222, 234, 3, true},
    error = {210, 234, 1, true},
    bar = {253, 236, 7, true},
    logo = {233, 86, 6, true, true},
    hint = {153, 236, 6},
}

local function palette(lib)
    lib.start_color()
    local colors = lib.COLORS
    local result, selected = {}, {}
    local index = 0
    for name, style in pairs(styles) do
        index = index + 1
        local attr = style[4] and 2097152 or 0
        local fg, bg = style[1], style[2]
        if colors < 256 then
            fg, bg = style[3], 0
            if style[5] then attr = attr + 262144 end
        end
        if colors >= 8 then lib.init_pair(index, fg, bg) end
        result[name] = {pair = colors >= 8 and index or 0, attr = attr}

        -- Selection changes only the background. Underline on limited palettes.
        if colors >= 256 then
            index = index + 1
            lib.init_pair(index, fg, selectionBackground)
            selected[name] = {pair = index, attr = attr}
        else
            selected[name] = {pair = result[name].pair, attr = attr + 131072}
        end
    end
    return result, selected
end

function Console.interactive()
    return ffi.C.isatty(0) == 1 and ffi.C.isatty(1) == 1
end

local function loop(lib, win, draw, key)
    lib.raw()
    lib.noecho()
    lib.keypad(win, true)
    lib.curs_set(0)
    pcall(function() lib.set_escdelay(40) end)
    local colors, selected = palette(lib)
    lib.wbkgdset(win, colors.base.pair * 256 + 32)

    local function write(x, y, text, role, active)
        local palette = active and selected or colors
        local color = palette[role or "base"]
        lib.wattrset(win, color.attr)
        lib.wcolor_set(win, color.pair, nil)
        lib.wmove(win, y - 1, x - 1)
        lib.waddnstr(win, text, #text)
    end

    while true do
        lib.werase(win)
        draw(lib.getmaxx(win), lib.getmaxy(win), write)
        lib.wrefresh(win)
        local code = lib.wgetch(win)
        if code < 0 or key(code) then break end
    end
end

function Console.run(draw, key)
    os.setlocale("", "ctype")
    local lib = ffi.load(ffi.os == "OSX" and "ncurses" or "libncursesw.so.6")
    local win = lib.initscr()
    assert(win ~= nil, "Could not initialize the terminal")
    local ok, why = xpcall(function() loop(lib, win, draw, key) end, debug.traceback)
    lib.endwin()
    if not ok then error(why, 0) end
end

return Console
