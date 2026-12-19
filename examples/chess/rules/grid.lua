-- Stable squares and mobile units share Strata's board and occupancy index.
return require("lua.standard").Grid {
    name="Board", cell="Tile", member="Unit",
    width=8, height=8, x="file", y="rank",
}
