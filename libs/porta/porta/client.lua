-- Expose just the participant-facing operations of a bound connection.
local Connection = require("porta.client.delivery.connection")
local facade = require("porta.client.facade")

return function(exchange, options)
    return facade(Connection.new(exchange, options))
end
