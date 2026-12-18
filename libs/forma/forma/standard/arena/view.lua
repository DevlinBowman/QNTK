-- Keep board art, overlays, and anchored sprite visits independent.
-- Scale their common parent once so hit testing follows every layer.
local function surface(F,board,o)
    local channel=o.channel or "arena"
    local Layout=F.layout {
        properties={hovered=false,select_on_hover=false,focus_key="",selected_key=""},
        measure=function(m)
            for i=1,m.count do m:measure(i,"intrinsic","intrinsic") end
            return board.width,board.height
        end,
        arrange=function(a)
            if o.clip then a:clip() end
            for i=1,a.count do a:place(i,0,0) end
        end,
        draw=function(c,region,_,borrow)
            if o.draw then o.draw(board,c,borrow) end
            for _,spot in ipairs(board.spots) do
                region(spot.key,spot.left,spot.top,spot.w,spot.h,channel,nil,spot.polygon)
            end
        end,
    }
    return Layout {children=o.layers or {}}
end

local function frame(F,board,o)
    local Content=surface(F,board,o)
    local Layout=F.layout {
        measure=function(m)
            m:measure(1,"intrinsic","intrinsic")
            local w,h=m.width or m.max_width,m.height or m.max_height
            local scale=math.min(w/board.width,h/board.height)
            if scale==math.huge then scale=1 end
            if o.integer and scale>=1 then scale=math.floor(scale) end
            return board.width*scale,board.height*scale
        end,
        arrange=function(a)
            local scale=math.min(a.width/board.width,a.height/board.height)
            if o.integer and scale>=1 then scale=math.floor(scale) end
            a:clip()
            local x,y=(a.width-board.width*scale)/2,(a.height-board.height*scale)/2
            local s=math.max(1e-9,scale)
            a:place(1,x,y,s,s)
        end,
    }
    return Layout {width=o.width,height=o.height,Content}
end

local pieces=require("forma.standard.arena.pieces")
return function(F,spec)
    local board=require("forma.standard.arena.geometry").new(spec)
    function board:paint(options) return require("forma.standard.arena.paint")(F,self,options) end
    function board:highlight(options) return require("forma.standard.arena.highlight")(F,self,options) end
    function board:piece(item) return pieces(F,self,{item},true) end
    function board:pieces(items) return pieces(F,self,items) end
    function board:view(options) return frame(F,self,options or {}) end
    return board
end
