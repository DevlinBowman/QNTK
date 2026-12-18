-- Compose a duplex transport for an admitted session or a LAN host.
return {
    discovery = require("porta.network.lan.discovery"),
    worker = require("porta.network.lan.worker"),
    server = require("porta.network.server"),
    client = require("porta.network.client"),
    participant = require("porta.network.lan.participant"),
    lan = require("porta.network.lan.host"),
}
