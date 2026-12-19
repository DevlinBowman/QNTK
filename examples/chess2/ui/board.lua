-- Compose the board from Forma buttons. Paint only the current public
-- position, the indexed move choices and the player's temporary preview.
local F = require("forma")
local B = require("ui.coordinates")
local Keys = require("ui.keys")
local Pieces = require("ui.pieces")
local Pickup = require("ui.pickup")
local markers = require("ui.markers")
local g = love.graphics

-- Keep two source pixels of the solid frame on each edge. The inner
-- 128 pixels still align with the original eight 80-unit targets.
local variant = 1
local board = F.assets {name="chess"}:sheet("board",{
    image={path="assets/Chess Boards/Type 1/chessBoardsWithBorder"..variant..".png",pixel=true},
    frames={width=132,height=132,count=1,regions={{x=14,y=14,w=132,h=132}}},
})

local function highlightMove(input,id)
    local view = input.match.view
    local last = view.moves[#view.moves]
    local value = view.board[id]
    if view.check and value==(view.turn==1 and B.king or -B.king) then
        g.setColor(.95,.34,.22,.86)
    elseif input.move.selected==id then
        g.setColor(1,.71,.25,.88)
    elseif last and (last.from==id or last.to==id) then
        g.setColor(.99,.85,.33,.46)
    else return end
    g.rectangle("fill",5,5,70,70)
end

local function highlight(input,id)
    local focus = input.preview or input.focus
    if not focus then return end
    if focus.id==id then
        local threatened = input.danger and focus.attackers
        return markers.outline(threatened and markers.coral or markers.mint)
    end
    if input.danger and focus.attackers then
        for _,source in ipairs(focus.attackers) do
            if source==id then return markers.outline(markers.coral) end
        end
    end
end

local function square(input,id,borrow,frame)
    highlightMove(input,id)
    local info = input.guide.pieces[id]
    if info and Pickup.current(input)~=id then
        Pieces.draw(borrow,input,info,frame)
    end
    if input.move.targets[id] then
        local source = input.guide.pieces[input.move.selected]
        Pieces.project(borrow,source,frame,info~=nil)
    end
    highlight(input,id)
end

return function(input)
    local Cell = F.button {
        properties={frame=1,label="",entity=0},
        draw=function(c,_,borrow) square(input,c.entity,borrow,c.frame) end,
    }
    Cell = Pickup.attach(Cell,input)
    local bounds = {x=0,y=0,w=640,h=640}
    local plane = F.plane(bounds)
    -- The source starts with a dark upper left tile. Keep a8 light and h1 light.
    local frame = {x=-10,y=-10,w=660,h=660}
    plane:add(frame,F.pixel_sprite {source=board,fit="stretch",width=frame.w,height=frame.h,flip_x=true})
    for rank=B.height,1,-1 do
        for file=1,B.width do
            local id = B.square(file,rank)
            local box = {x=(file-1)*80,y=(B.height-rank)*80,w=80,h=80}
            local cell = Cell {id=Keys.square(id),entity=id,label="Square "..B.name(id),width=box.w,height=box.h,frame=F.props.frame}
            plane:add(box,cell)
        end
    end
    local Board = F.component {properties={frame=1},body=plane:build()}
    return Board {}
end
