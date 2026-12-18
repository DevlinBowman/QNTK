# Finding a Porta behavior

[Public API](../README.md) · [Entry point](../porta.lua) · [Headless runner](../tests/run.lua)

[Session authority](authority/session.lua) binds a participant to a channel. The [client](client.lua) presents the decision issued on that channel. Follow a submitted row back through its original page to check who can act and which revision is current.

| What are you changing? | Follow the implementation | Check the behavior |
| --- | --- | --- |
| Who controls a seat and when access ends | [Participants](authority/participant.lua), [channels](authority/channel.lua) and [publication](authority/publication.lua) | [Authority](../tests/features/authority/) |
| Which choices a screen can offer | The [client API](client/facade.lua) exposes [decisions](client/decisions/). [Issued rows](client/decisions/issued.lua) retain page identity. | [Scope](../tests/features/client/scope.lua) and [controls](../tests/features/client/controls.lua) |
| Delayed responses, retries and reconnects | [Delivery](client/delivery/) correlates responses and maintains the projection. The [remote client](client/remote.lua) replaces a failed connection. | [Delivery](../tests/features/client/delivery.lua) and [synchronization](../tests/features/client/synchronization.lua) |
| Host policy and isolated rooms | [Rooms](rooms.lua) manage admission. [Remote authority](authority/remote/) owns each binding's lifetime and traffic. | [Hosting](../tests/features/hosting/) |
| Network discovery and transport | [Network](network.lua) exposes the [LAN](network/lan/) and connected peer APIs. [Transport](transport/) handles recording and framing. | [Discovery](../tests/features/network/discovery.lua) and [recording](../tests/features/transport/recording.lua) |
| Connecting a rules engine or interface | [Strata provider](providers/strata.lua) and [Forma controls](forma.lua) | [Adapter checks](../tests/integration/) |

Run `lua tests/run.lua` or `luajit tests/run.lua` from the Porta root. The core suite uses a [local provider](../tests/support/provider.lua). The [adapter commands](../README.md#run-the-checks) load the corresponding library separately.
