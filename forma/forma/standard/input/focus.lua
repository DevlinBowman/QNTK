-- Traverse the same active region set as spatial navigation. Export
-- detached semantics to the host without assuming an OS accessibility API.
local function traversal(Navigation, valid)
    function Navigation:sequence()
        self.pointer:refresh()
        local out = {}
        local items = self.pointer.items
        for i=#items,1,-1 do
            local b = items[i]
            if valid(self,b) then out[#out+1] = b end
        end
        return out
    end

    function Navigation:step(backward, wrap)
        local current = self:resolve()
        local list = self:sequence()
        if #list == 0 then return self:focus(nil) end
        local index = backward and #list+1 or 0
        for i,b in ipairs(list) do if b == current then index = i break end end
        index = index + (backward and -1 or 1)
        if wrap ~= false then index = (index-1)%#list+1 end
        return self:focus(list[index] or current)
    end

    function Navigation:key(key, shift, mapping)
        local k = mapping and mapping[key] or key
        if k == "tab" then return self:step(shift) end
        if k == "return" or k == "space" or k == "a" then return self:activate() end
        if k == "escape" or k == "b" then
            if #self.stack > 0 then return self:modal(nil) end
            return self:focus(nil)
        end
        local d = ({ dpup="up", dpdown="down", dpleft="left", dpright="right" })[k] or k
        if d=="left" or d=="right" or d=="up" or d=="down" then return self:move(d) end
    end

end

return function(Navigation,valid)
    traversal(Navigation,valid)
    function Navigation:describe(labels)
        local current, out = self:resolve(), {}
        for i,b in ipairs(self:sequence()) do
            local info = labels and labels(b.key,b.owner) or {}
            out[i] = { key=b.key, role=info.role or "button", label=info.label or b.key,
                value=info.value, description=info.description, focused=b==current,
                x=b.x,y=b.y,width=b.width,height=b.height }
        end
        return out
    end

    function Navigation:indicator(options)
        local b = self:resolve()
        if not b then return end
        local o, g = options or {}, love.graphics
        if o.draw then return o.draw(b) end
        g.push("all")
        local c = o.color or {1,1,1}
        g.setColor(c[1],c[2],c[3],c[4] or 1)
        g.setLineWidth(o.width or 2)
        g.rectangle("line",b.x,b.y,b.width,b.height,o.radius or 0)
        g.pop()
    end
end
