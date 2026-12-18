-- Translate standard gamepad buttons once for Forma controls, spatial
-- navigation and hosts that bind their own action regions.
local keys = {a="return",b="escape",dpup="up",dpdown="down",dpleft="left",dpright="right"}
return function(button) return keys[button] end
