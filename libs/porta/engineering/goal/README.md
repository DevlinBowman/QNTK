# Porta design principles

A developer declares who participates and how each participant is controlled. Porta maintains the relationship between that declaration, the game's authorized endpoint and each successive connection. Keep the [Strata implementation guide](../../../strata/engineering/goal/implementation-guide.md) in mind when deciding what to preserve and what to share.

## Start with one counterexample

A player opens a choice. Another participant commits a decision. The first screen is now showing a stale branch. Strata can reject a late submission, but the screen cannot know when to retire the branch without polling or a signal. The host already knows when it discards cached pages. Publish that fact once at the same boundary.

Before extending Porta, identify which guarantee the existing composition lacks. Try the game provider, the bound exchange and the client separately. Give the change to the narrowest owner and keep the previous paths working through that owner.

## Preserve the distinctions an author made

| Identity | Owner and lifetime |
| --- | --- |
| Seat | The game identifies the actor. The application designates the participant and its controller. A spectator needs its own public projection. |
| Endpoint | The provider maintains the seat's disclosure and reference scope across reads. A controller change leaves game policy with the provider. |
| Binding | A seat binding can survive a bounded transport interruption. Controller replacement revokes it and its receipt. |
| Attachment | Each successful reconnect advances the transport epoch. Old callbacks, requests and controls cannot act through the new attachment. |
| Room | Presence never assigns a seat. A match starts only after all designated seats are connected. Lobby leadership grants no gameplay authority. |
| Decision | The provider supplies the game revision. Porta retires all cached pages together at a new generation, even if the game revision stayed the same. |
| Request | A binding, attachment epoch and request ID identify an attempt. Retry the original input until its outcome is known. A later change can retire a page while the receipt remains recoverable. |
| Presentation | A control belongs to the mounted decision and its selection. Detaching the control releases its listener. The application owns the client lifetime. |

A notice grants no gameplay authority. It can retire a decision and cancel an obsolete forecast. The next read still passes through the receiving seat's provider. Only the provider can admit an action or explain a gameplay refusal.

## Keep the application in charge of policy

The application chooses participants, which controller replaces a disconnected one, when to advance opponents, how to deliver messages and which public interactions to record. A UI receives a client. A bot receives a scoped decision. A trusted operator can inspect participant and binding metadata without reading gameplay. Local play, remote delivery and offline fixtures share the same client operations.

## Review a change through its lifetime

1. Declare the relevant fact once. Follow it through binding, publication, replacement and shutdown. Check both current and retained results.
2. Combine the change with another feature, such as a spectator watching a bot, a dropped receipt followed by another move, or a recorded branch interrupted by a notification.
3. Verify the public result and the absence of unintended work. Count reads, submissions, redraw work and callbacks after retirement where applicable.
4. Keep game policy out of the host and presentation out of the client. Exercise an independent game and run a recorded frontend with authority imports disabled.

See the [public API and executable checks](../../README.md) for implementation evidence.
