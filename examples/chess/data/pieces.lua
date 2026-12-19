-- Travel enters an empty square. Attack threatens a square and can take
-- an enemy there. Abilities can share a pattern without implying one another.
local knight = {pattern={
    {-2,1}, {-1,2}, {1,2}, {2,1},
    {-2,-1}, {-1,-2}, {1,-2}, {2,-1},
}}
local adjacent = {pattern={
    {-1, 1}, {0, 1}, {1, 1},
    {-1, 0},         {1, 0},
    {-1,-1}, {0,-1}, {1,-1},
}}
local straight = {pattern={"orthogonal"}}
local diagonal = {pattern={"diagonal"}}
local queen = {pattern={"orthogonal","diagonal"}}

return {
    Knight = {movement={{Travel=knight}, {Attack=knight}}},
    Bishop = {movement={{Travel=diagonal}, {Attack=diagonal}}},
    Rook = {movement={{Travel=straight}, {Attack=straight}}},
    Queen = {movement={{Travel=queen}, {Attack=queen}}},
    King = {movement={{Travel=adjacent}, "Castle", {Attack=adjacent}}},

    Pawn = {
        relative = true,
        movement = {
            {Advance = {offset={0,1}}},
            {Advance = {
                offset = {0,2},
                jump = false,
                requires = "OnStartingRank",
                grants = "EnPassantVulnerability",
            }},
            {Attack = {pattern={{-1,1}, {1,1}}}},
            "EnPassant",
        },
        promotion = {
            when = "ReachesFinalRank",
            choices = {"Queen", "Rook", "Bishop", "Knight"},
        },
    },
}
