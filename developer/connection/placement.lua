-- Keep the tools on the game's display, preferring adjacent space and
-- falling back to the right edge on a narrow desktop.
return function(window,graphics)
    local x,y,display = window.getPosition()
    local w,h = window.getDesktopDimensions(display)
    local width,gap = 448,12
    local right,left = x+graphics.getWidth()+gap,x-width-gap
    local edge = math.max(0,w-width-gap)
    local tx = right<=edge and right or (left>=0 and left or edge)
    local ty = math.max(0,math.min(y,h-540))
    return ("%d,%d,%d,%d"):format(tx,ty,display,math.min(768,h-ty-gap))
end
