-- Group the Inspector's available pages by task. Explain what each reader
-- can answer without imposing a particular game's vocabulary.
local Guide = {}
local groups = {
    {"ISSUES", "Diagnostics"},
    {"GAME", "Declarations", "Rules", "Configuration"},
    {"STRATA", "Standard", "Definitions", "Fields"},
    {"MATCH", "Objects", "Eligibility", "Trace"},
    {"ENGINE", "Records", "Lookups", "Storage", "Retention"},
}

local descriptions = {
    Standard = "Use → and ← to explore groups or / to search every call. Enter opens the selected item.",
    Diagnostics = "What stopped the game from opening? Select a finding to see the cause and suggested fix.",
    Declarations = "Use → and ← to expand or collapse a declaration. Enter opens the contract.",
    Definitions = "What Strata can run or record. Follow a program back to its declaration.",
    Fields = "What each object can store. Inspect a field's type, starting value and visibility.",
    Rules = "Which rules respond to an event, and when they run.",
    Configuration = "Try different starting settings in an isolated match.",
    Objects = "What exists right now. Open an object to inspect its values and history.",
    Eligibility = "What the current player can see and do. Press a to explore available choices.",
    Trace = "What happened and why. Open the journal or follow an action through its consequences.",
    Records = "Data the game registered at setup, organized by collection and key.",
    Lookups = "How often Strata evaluated a query or reused an earlier result.",
    Storage = "How Strata stores changes, shared values and expired history.",
    Retention = "Which history Strata keeps for each program and why.",
}

function Guide.order(menu)
    local byName, result = {}, {}
    for _, item in ipairs(menu) do byName[item.label] = item end
    for _, group in ipairs(groups) do
        for i = 2, #group do
            local item = byName[group[i]]
            if item then
                item.group = group[1]
                result[#result + 1] = item
            end
        end
    end
    for _, item in ipairs(menu) do
        if not item.group then
            item.group = "MORE"
            result[#result + 1] = item
        end
    end
    return result
end

local kinds = {
    query = "Reads the current state and returns an answer without changing it.",
    procedure = "Runs a sequence of steps when another operation calls it.",
    command = "An entry point for submitting an action to the game.",
    fact = "An occurrence the game can publish and other rules can respond to.",
}

function Guide.describe(page)
    local path, catalog = page.path, page.source.catalog
    if page.tab == "trace" then
        if path[1] == "Diagnostics" then return "Problems recorded while the game was running." end
        if not path[1] then return descriptions.Trace end
        return page.title
    end
    if not path[2] then return descriptions[path[1]] end
    if path[1] == "Standard" then
        if page.title:sub(1, 4) == "Std." then return "Linked declarations use this constructor in the current game." end
        return "Open a call for its implementation, source location and linked game declarations."
    end
    if path[1] == "Diagnostics" then return page.title end
    if path[1] == "Definitions" or path[1] == "Fields" then
        local def = catalog[path[1]][path[2]]
        if def and #path == 2 then return def.Purpose or kinds[def.kind] end
    end
    if path[1] == "Declarations" then
        if path[3] == "Capabilities" then return "Declared role · execution type → result. Open a fact for its publication history." end
        if path[3] == "Membership" then return "Owners with at least one current member. Open an owner to inspect its ordered list." end
        if path[3] == "Instances" then return "Live objects linked to this declaration by their setup records." end
        if path[3] == "Programs" then return "Programs supplied by this declaration." end
        if path[3] == "usedBy" then return "Declarations that refer to this one." end
        if path[3] == "uses" then return "Other declarations this one refers to." end
        if path[3] == "contract" then return "The values and relationships that define this concept." end
        if #path == 2 then return "Open contract for the specification or usedBy to find its callers." end
    end
    if path[1] == "Eligibility" and #path == 2 and (path[2] == "routes" or path[2] == "answers") then
        return "Enter inspects a choice. Press p to play it in this match."
    end
end

return Guide
