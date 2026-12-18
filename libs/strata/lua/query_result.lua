-- Recognize both collection kinds at the host boundary before expanding their values.
local M={}

function M.collection(kind)
    return kind=="list" or kind=="event_list"
end

return M
