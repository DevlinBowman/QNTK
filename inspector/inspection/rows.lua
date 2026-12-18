-- Bound the rows in each transport frame independently of list length. Keep
-- destinations on the host, outside the companion's data records.
local Rows = {}
Rows.__index = Rows
local limit = 80

function Rows.new(title,offset)
    local report = {title=title,rows={},offset=offset}
    return setmetatable({report=report,links={},count=0},Rows)
end

function Rows:add(label,value,link)
    self.count = self.count+1
    local i = self.count-self.report.offset
    if i<1 or i>limit then return end
    self.links[i] = link
    self.report.rows[i] = {
        label=tostring(label):sub(1,100),value=tostring(value or ""):sub(1,160),
        link=link~=nil,kind=link and link.kind,
    }
end

function Rows:publish()
    self.report.total = self.count
    if self.count>limit then self.report.capacity=limit end
    return self.report,self.links
end

function Rows.clamp(offset,count)
    return math.max(0,math.min(offset,count-limit))
end

function Rows.reveal(offset,index,count)
    if index<=offset or index>offset+limit then
        return Rows.clamp(index-math.floor(limit/2),count)
    end
    return offset
end

function Rows.keys(data)
    local keys = {}
    for key in pairs(data) do
        if type(key)=="string" or type(key)=="number" then keys[#keys+1]=key end
    end
    table.sort(keys,function(a,b)
        if type(a)==type(b) then return a<b end
        return type(a)=="number"
    end)
    return keys
end

function Rows.scalar(value)
    local kind = type(value)
    if kind=="number" and value%1==0 then return tostring(value) end
    if kind=="number" then return ("%.6g"):format(value) end
    if kind=="boolean" then return tostring(value) end
    if kind=="string" then return value:gsub("%c"," "):sub(1,120) end
end

function Rows.tree(title,root,path,offset,start,links)
    local names = {title}
    for i=start or 1,#path do
        local key = path[i]
        local child = rawget(root,key)
        if type(child)~="table" or getmetatable(child) then
            for j=#path,i,-1 do path[j]=nil end
            break
        end
        root = child
        names[#names+1] = tostring(key)
    end
    local data = root
    title = table.concat(names," / ")
    local rows = Rows.new(title:sub(-100),offset)
    for _,key in ipairs(Rows.keys(data)) do
        local value = data[key]
        if type(value)=="table" and not getmetatable(value) then
            local count = #Rows.keys(value)
            rows:add(key,count..(count==1 and " entry" or " entries"),{key=key})
        else
            local text = Rows.scalar(value)
            if text then rows:add(key,text,links and links[key]) end
        end
    end
    return rows
end

-- Allow a long ordered source to resolve only the visible labels.
function Rows:append(count,render)
    local base = self.count
    for index=math.max(1,self.report.offset-base+1),math.min(count,self.report.offset+limit-base) do
        self.count = base+index-1
        self:add(render(index))
    end
    self.count = base+count
end

return Rows
