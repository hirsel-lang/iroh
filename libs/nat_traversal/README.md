# NAT traversal state machine

`hirsel.ai/nat_traversal` implements the bounded client and server state machine for NAT traversal rounds, probe scheduling, challenge response matching, retry backoff, and expiry. It performs no socket I/O and depends only on `std` and `hirsel.ai/multipath`.

Construct state via `from_negotiated` using `multipath.NegotiatedExtensions`. New connections start in `Pending` admission and refuse local address disclosure, round initiation, inbound route activation, and probing until `decide_admission(Allow)` is called.

Local and remote candidate sets are bounded by the directional limits negotiated in `multipath.NatTraversalNegotiated`. Outbound control frames (`AddAddress`, `RemoveAddress`, `ReachOut`) use `multipath.ExtensionFrame`, and `handle_frame` validates packet space, negotiation, and role through `multipath.validate_recv_frame`. Only the client role marks matched `PATH_RESPONSE` probes as paths to open.

Generic path selection, liveness, keep-alives, relay fallback, and holepunch pacing belong to `hirsel.ai/paths`.
