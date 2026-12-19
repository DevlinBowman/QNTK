-- Narrow a trusted host's search to cells on the declared axes or offsets.
-- Obstruction, occupancy and eligibility still belong to the full rule.
local sequence = require("lua.sequence")
return function(grid,session,source,patterns,orientation)
    assert(grid.marker,"expected material cells")
    assert(session:get(source,grid.marker)==1,"expected a source cell")
    local sign = orientation==nil and 1 or orientation
    assert(sign==1 or sign==-1,"expected an orientation of 1 or -1")
    local x,y = session:get(source,grid.x),session:get(source,grid.y)
    local cells,seen = {},{}
    local function include(ids)
        for _,id in ipairs(ids) do
            if not seen[id] and session:get(id,grid.marker)==1 then
                seen[id] = true
                cells[#cells+1] = id
            end
        end
    end
    for _,pattern in ipairs(sequence(patterns,"patterns")) do
        if grid.registered[pattern] then
            for _,pair in ipairs(pattern.axes) do
                local axis = pair[1]
                include(session:find(axis,session:get(source,axis),grid.marker,1))
            end
        else
            for _,point in ipairs(grid.offsets(pattern,"pattern").offsets) do
                local col,row = x+sign*point[1],y+sign*point[2]
                if col>=1 and col<=grid.width and row>=1 and row<=grid.height then
                    include(session:find(grid.x,col,grid.y,row))
                end
            end
        end
    end
    table.sort(cells)
    return cells
end
