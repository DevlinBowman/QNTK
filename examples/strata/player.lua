-- Drive a published route or answer through a bound endpoint. Check forecast isolation and safe receipt retries.
local view = {kind="view",version=1}

return function(endpoint,command,value)
    local snapshot = endpoint(view)
    local preview
    local message = {version=1,revision=snapshot.revision,id=tostring(snapshot.revision)}
    if type(command)=="table" then
        message.route,preview=assert(command.route),command.preview
    elseif command then
        for _, option in ipairs(snapshot.routes) do
            if option.name==command then message.route,preview=option.route,option.preview end
        end
        assert(message.route,command)
    else
        preview=snapshot.request.preview
        message.answer,message.value=snapshot.request.id,value
    end
    if preview~=false then
        message.kind="preview"
        local forecast=assert(endpoint(message))
        assert(not forecast.view.hand and endpoint(view).revision==snapshot.revision)
    end
    message.kind="submit"
    local receipt=assert(endpoint(message))
    assert(endpoint(message).revision==receipt.revision)
end
