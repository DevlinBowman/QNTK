-- Let games on the SDK search path load Strata before loading QNTK.
-- Standalone games use the same entry point from libs/strata.
local root = assert(debug.getinfo(1,"S").source:match("^@(.-)strata%.lua$"))
local lib = root.."libs/strata/"
package.path = lib.."?.lua;"..lib.."?/init.lua;"..package.path
return require("lua.strata")
