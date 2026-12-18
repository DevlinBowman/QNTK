-- Bind behavior to visits, never to shared declarations. Each kit owns
-- its routing table and skin, while applications retain the LÖVE callbacks.
return function(F,spec)
    local kit={theme=require("forma.standard.controls.theme")(F,spec),owners=setmetatable({},{__mode="k"})}
    function kit:widget(kind,options,body)
        local widget={kind=kind,options=options,body=body,value=options.value}
        function widget:register(visit,handler)
            kit.owners[visit]=handler or self
        end
        function widget:bind(visit)
            assert(not self.root or not self.root:alive(),"control already mounted")
            self.root=visit
            if self.connect then self:connect(visit) else self:register(visit) end
            return self
        end
        function widget:publish(value)
            self.value=value
            if options.changed then options.changed(value,self) end
            return true
        end
        return widget
    end
    function kit:input(ui)
        return require("forma.standard.controls.router")(F,ui,self.owners)
    end
    for _,name in ipairs({"basic","fields","choices","containers","feedback"}) do
        require("forma.standard.controls.widgets."..name)(F,kit)
    end
    return kit
end
