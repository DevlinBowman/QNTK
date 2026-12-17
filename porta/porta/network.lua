-- Compose a duplex transport for an admitted session or a LAN host.
return {
    discovery = require("porta.lan.discovery"),
    worker = require("porta.lan.worker"),
    server = require("porta.network.server"),
    client = require("porta.network.client"),
    participant = require("porta.lan.participant"),
    lan = require("porta.lan.host"),
}
