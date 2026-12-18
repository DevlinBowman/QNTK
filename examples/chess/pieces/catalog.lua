-- Bind the authored pieces to existing board codes at the position
-- boundary. Promotion, attack queries and rendering share these references.
local Chess = require("chess")
local catalog = Chess.roster.catalog()

-- Publish even unused pieces in the same book as their composed applications.
catalog.graph = require("lua.standard.symbols").catalog()
catalog.graph:declareAll(catalog.items())
return catalog
