-- Split bordered Android artwork or explicit insets into alternating
-- fixed and stretchable runs. Collapse the center first on tiny targets.
local function runs(n,black)
    local result,previous={},nil
    for i=1,n-2 do
        local on=black(i)
        if previous~=on then
            result[#result+1]={ start=i,length=0,stretch=on }
            previous=on
        end
        local run=result[#result]
        run.length=run.length+1
    end
    return result
end

local function plain(n,a,b)
    assert(a+b<n,"nine-patch has no interior")
    return {{start=0,length=a},{start=a,length=n-a-b,stretch=true},{start=n-b,length=b}}
end

local function axis(parts,size)
    local fixed,stretch=0,0
    for _,r in ipairs(parts) do
        if r.stretch then stretch=stretch+r.length else fixed=fixed+r.length end
    end
    assert(stretch>0,"missing stretch marks")
    local result,pos={},0
    for _,r in ipairs(parts) do
        local scale=r.stretch and math.max(0,size-fixed)/stretch or math.min(1,size/math.max(1,fixed))
        if r.length*scale>0 then
            result[#result+1]={src=r.start,len=r.length,scale=scale,pos=pos}
            pos=pos+r.length*scale
        end
    end
    return result
end

return function(F,source,tint)
    local seal,read=F.record("patch segments")
    function F.patch_marks(data)
        local w,h=data:getDimensions()
        local function black(x,y)
            local r,g,b,a=data:getPixel(x,y)
            return a>.5 and r+g+b<.1
        end
        local xs=runs(w,function(i) return black(i,0) end)
        local ys=runs(h,function(i) return black(0,i) end)
        return seal {xs=xs,ys=ys,w=w,h=h}
    end
    local function paint(c,_,_,borrow)
        local item=borrow(c.source)
        local w,h=item:dimensions()
        local p=read(c.insets)
        if p.w then assert(w==p.w and h==p.h,"patch dimensions changed") end
        local xs=axis(p.xs or plain(w,p[1],p[3]),c.width)
        local ys=axis(p.ys or plain(h,p[2],p[4]),c.height)
        tint(c)
        for _,x in ipairs(xs) do
            for _,y in ipairs(ys) do
                local quad=item:slice(x.src,y.src,x.len,y.len)
                love.graphics.draw(item:get(),quad,x.pos,y.pos,0,x.scale,y.scale)
            end
        end
    end
    local insets=F.property {type="patch segments",default={0,0,0,0},
        check=function(v)
            if read(v) then return true end
            if type(v)~="table" then return false end
            for i=1,4 do
                if type(v[i])~="number" or v[i]<0 or v[i]%1~=0 then return false end
            end
            return true
        end,
        normalize=function(v) return read(v) and v or seal {v[1],v[2],v[3],v[4]} end}
    F.ninepatch=F.visual { properties={source=source,insets=insets,tint=F.color,opacity=1},
        measure=function(m)
            local w,h=m:resource(m.props.source):dimensions()
            local border=read(m.props.insets).w and 2 or 0
            return m.width or w-border,m.height or h-border
        end,draw=paint }
end
