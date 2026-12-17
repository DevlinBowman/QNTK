-- Consume an already decoded Aseprite JSON array export. File loading
-- remains host-owned. Preserve source trim, millisecond durations and tags.
return function(catalog,name,image,data)
    local first=assert(data.frames[1],"use an ordered JSON array export")
    local size=first.sourceSize
    local regions,tags={},{}
    for i,row in ipairs(data.frames) do
        assert(not row.rotated,"rotated atlas frames are unsupported")
        assert(row.sourceSize.w==size.w and row.sourceSize.h==size.h,"varying source canvas")
        local rect,trim=row.frame,row.spriteSourceSize
        regions[i]={x=rect.x,y=rect.y,w=rect.w,h=rect.h,
            offset_x=trim.x,offset_y=trim.y,duration=row.duration/1000}
    end
    for _,tag in ipairs(data.meta and data.meta.frameTags or {}) do
        assert(not tags[tag.name],"duplicate tag")
        assert(tag.from>=0 and tag.to>=tag.from and tag.to<#regions,"invalid frame tag")
        tags[tag.name]={first=tag.from+1,last=tag.to+1,direction=tag.direction}
    end
    return catalog:sheet(name,{image=image,frames={width=size.w,height=size.h,
        count=#regions,regions=regions}}),tags
end
