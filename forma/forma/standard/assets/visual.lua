-- Draw managed images and sprites using the same measurement and native
-- draw hooks available to any application visual.
local Fit=require("forma.standard.assets.fit")
return function(F)
    local function visual(kind)
        local source = F.property {
            type = kind, default = false,
            check = function(value) return value == false or F.is_asset(value, kind) end,
        }
        local unit = F.number {default=.5,min=0,max=1}
        local pivot = F.property {type="source coordinate",default=false,check=function(n)
            return n==false or type(n)=="number" and math.abs(n)<math.huge
        end}
        local props = { pivot_x=pivot,pivot_y=pivot,source=source,fit="stretch",anchor_x=unit,anchor_y=unit,pixel=false,
            flip_x=false,flip_y=false,tint=F.color,opacity=F.number {default=1,min=0,max=1} }
        if kind=="image" then require("forma.standard.assets.patch")(F,source,Fit.tint) end
        if kind == "sheet" then props.frame = F.number { default = 1, min = 1 } end
        return F.visual {
            properties = props,
            measure = function(m)
                if m.width and m.height then return m.width, m.height end
                local ref = assert(m.props.source, "missing asset source")
                local w, h = m:resource(ref):dimensions()
                return m.width or w, m.height or h
            end,
            draw = function(c, _, _, borrow)
                assert(borrow and c.source, "image requires source and UI resources")
                local item = borrow(c.source)
                Fit.draw(c,item,kind=="sheet" and item:quad(c.frame) or nil)
            end,
        }
    end
    F.image, F.sprite = visual("image"), visual("sheet")
    F.pixel_image=F.image:extend {pixel=true,fit="contain"}
    F.pixel_sprite=F.sprite:extend {pixel=true,fit="contain"}
end
