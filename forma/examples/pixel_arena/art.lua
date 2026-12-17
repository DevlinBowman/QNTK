-- Author a little lantern courier and woven stone tiles using palette
-- indices only. Swap the inks without changing artwork or animation.
local Art={}
Art.day={a={.28,.52,.57},b={.22,.42,.51},c={.54,.72,.70},d={.09,.16,.26},
    e={.35,.64,.62},s={.10,.26,.34}}
Art.night={a={.26,.23,.48},b={.17,.17,.37},c={.82,.56,.98},d={.04,.05,.14},
    e={.41,.31,.62},s={.15,.10,.24}}
local tile={
    "cccccccccccc",
    "c..........s",
    "c..e.......s",
    "c.e........s",
    "c..........s",
    "c.......s..s",
    "c..........s",
    "c..e.......s",
    "c..........s",
    "csssssssssss",
}
function Art.tile(p,spot,path)
    p:texture(path,tile)
end

local coat={
    "......gg.....",
    ".....gyyg....",
    "......gg.....",
    "....kkkkk....",
    "...kwwwwwk...",
    "..kwtttttwk..",
    "..kwkkkkkwk..",
    "..kwkckckwk..",
    "...kwwwwwk...",
    "..krrrrrrrk..",
    "..kkrtttrkk..",
    "...ktttttk...",
    "....kkkkk....",
    "....kk.kk....",
}
local function blink(p)
    p:rect(5,7,3,1,"k")
    p:dot(6,1,"w")
end
function Art.actor(F)
    return F.pixelart {
        palette={k={.06,.10,.18},w={1,.96,.82},r={.98,.30,.24},
            t={.29,.74,.76},c={.68,.99,1},g={1,.72,.19},y={1,1,.6}},
        frames={{rows=coat},{rows=coat,draw=blink}},
    }
end
return Art
