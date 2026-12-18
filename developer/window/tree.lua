-- Pin the open ancestry above its children. The two scroll regions
-- share indentation so the current branch remains visible during a long read.
local F = require("forma")
local Theme = require("developer.window.theme")
local Tree = {}

local function rail(page,depth,height,last)
    local step = page.step
    local function draw()
        local x = (depth-1)*step+math.floor(step/2)
        Theme.fill(Theme.edge,x,0,1,last and height/2 or height)
        Theme.fill(Theme.edge,x,height/2,math.max(1,step/2-1),1)
    end
    return F.visual {width=depth*step,height=height,draw=draw} {}
end

function Tree.wrap(page,body,depth,height,last)
    if depth==0 then return body end
    return F.row {rail(page,depth,height,last),body}
end

local function branch(page,index,name,current)
    local depth = index-1
    local width = page.width-14-depth*page.step
    local text = F.text {text="     "..name,width=width-14,font=current and page.font or page.small,
        wrap="none",overflow="ellipsis",color=current and Theme.mint or Theme.kind(page.live.kinds[index])}
    local button = page.kit:button {id="branch:"..index,width=width,height=28,
        content=text,draw=Theme.branch(current),
        clicked=function() page:send("branch",index,page.live.version) end}
    page.branchButtons[index]=button
    return Tree.wrap(page,button.body,depth,28,true)
end

function Tree.body(page)
    local names = page.live and page.live.tree or {}
    page.depth = #names
    page.step = math.max(2,math.min(16,math.floor(page.width*.29/math.max(1,page.depth))))
    page.branchButtons = {}
    local parts = {}
    for i,name in ipairs(names) do parts[i]=branch(page,i,name,i==#names) end
    if #parts==0 then parts[1]=F.text {font=page.font,text="…",color=Theme.muted} end
    local h = math.min(math.max(1,#names)*28,math.floor((page.height-210)*.46))
    local tree = page.kit:scroll {id="tree",width=page.width,height=h,content=F.column(parts)}
    local function bind(root)
        tree:bind(root)
        for i,button in ipairs(page.branchButtons) do
            local row = root:child(1):child(i)
            button:bind(i==1 and row or row:child(2))
        end
        tree.controller:to(root:measurement().limit)
    end
    return {body=tree.body,bind=bind,height=h,scroll=tree}
end

return Tree
