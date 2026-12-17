-- Tie a decision subscription to the mounted visit. A shared control kit may
-- supply its UI at bind time instead of creating a separate input router.
return function(widget, menu, ui)
    local stop, lease
    local function disconnect()
        if stop then stop() end
        if lease then lease:release() end
        stop, lease = nil, nil
        menu:detach()
    end
    local function track(owner)
        if not lease and stop then
            lease = owner:lease { owner = widget.root, retire = disconnect }
        end
    end
    function widget:connect(root)
        if stop then disconnect() end
        stop = menu.client:watch(function(reason, recovery)
            if not root:alive() then return disconnect() end
            menu:reconcile(reason, recovery)
        end)
        if ui then track(ui) end
        menu:refresh()
    end
    function widget:disconnect() disconnect() end
    return track
end
