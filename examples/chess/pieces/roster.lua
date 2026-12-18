-- Record a piece's position code, notation and endgame policy together.
-- Resolve configured variants when Strata builds the ordered catalog.
return function(Chess)
    local roster = {names={},codes={},letters={},symbols={},material={}}
    local names, catalog = {}
    local policies = {king=true,bishop=true,knight=true,sufficient=true}

    function roster.register(piece,code,letter,material)
        assert(not catalog,"piece registration closed")
        Chess.Piece.check(piece,"registration")
        local name = piece.name
        local key = name:lower()
        assert(not Chess[name] and not roster.codes[key],"duplicate piece "..name)
        assert(type(code)=="number" and code>0 and code%1==0,"expected positive piece code")
        assert(not names[code],"duplicate piece code "..code)
        assert(type(letter)=="string" and letter:match("^[A-Z]$"),"expected uppercase FEN letter")
        assert(not roster.symbols[letter],"duplicate FEN letter "..letter)
        assert(policies[material],"missing or unknown material policy for "..name)
        names[code],Chess[name] = name,piece
        roster.names[code],roster.codes[key] = key,code
        roster.letters[code],roster.symbols[letter] = letter,code
        roster.material[code] = material
        return piece
    end

    -- Notation and material belong to the roster. Pass every other field
    -- to the declared Piece constructor so it can reject unknown inputs.
    local function declare(name,entry,configure)
        local spec = {}
        for key,value in pairs(entry) do
            if key~="code" and key~="letter" and key~="material" then spec[key] = value end
        end
        if configure then configure(name,spec) end
        local piece = Chess.Piece(name)(spec)
        if not configure then return roster.register(piece,entry.code,entry.letter,entry.material) end
        local code = entry.code
        assert(names[code]==name and roster.letters[code]==entry.letter and roster.material[code]==entry.material,
            "variant must preserve the registered identity of "..name)
        Chess[name] = piece
        return piece
    end

    function roster.declarations(configure)
        return function(name)
            return function(entry) return declare(name,entry,configure) end
        end
    end

    function roster.catalog()
        if catalog then return catalog end
        local items = {}
        for code,name in pairs(names) do
            local piece = Chess.Piece.check(Chess[name],name)
            assert(piece.name==name,"expected registered piece "..name)
            items[code] = piece
        end
        catalog = Chess.Piece:catalog(items)
        return catalog
    end
    return roster
end
