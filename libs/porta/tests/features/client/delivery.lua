-- Exercise uncertain submissions and out-of-order previews on a bound connection.
local Porta = require("porta")
local session = require("tests.support.session")
local fixture, check = session.fixture, session.check

local function uncertain()
    local host, counts = fixture()
    local exchange = host:bind("left")
    local lost
    local client = Porta.connect(function(request)
        local response = exchange(request)
        if request.kind == "submit" and not lost then
            lost = request
            return nil, "timeout"
        end
        return response
    end)
    local row = client:actions()[1]
    check("timeout", client:submit(row))
    check("retry pending", client:submit(row))
    assert(client:retry().revision == 1 and counts.revision == 1)
    lost.input.route = "different"
    assert(exchange(lost).reason == "conflicting retry")
    check("nothing to retry", client:retry())
    check("unsupported version", exchange { version = -1 })
    assert(client:view().count == 1)
    host:close()
end

local function delayed()
    local host = fixture()
    local exchange, pending, seen = host:bind("left"), {}, {}
    local function send(request, finish)
        local reply = exchange(request)
        pending[#pending + 1] = function() finish(reply) end
    end
    local function receive(value) seen[#seen + 1] = value.route end
    local client = Porta.connect(exchange, { send = send })
    local root = client:actions()[1]
    local child = client:choices(root).routes[1]
    assert(client:request_preview(root, receive))
    assert(client:request_preview(child, receive))
    pending[2]()
    pending[1]()
    pending[2]()
    assert(client:request_preview(root, receive))
    assert(client:submit(root))
    pending[3]()
    assert(#seen == 1 and seen[1] == child.route)
    host:close()
end

uncertain()
delayed()
