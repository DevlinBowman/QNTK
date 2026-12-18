-- Chess v4 uses the same executable rules as v5 with the earlier catalog.
local build = require("rules.game")
local catalog = require("pieces.catalog")
local legacy = require("migrations.legacy_catalog")
return function(initial)
    return build(initial,legacy(catalog.graph))
end
