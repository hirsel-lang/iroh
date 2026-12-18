# Route selection for a peer

Create a manager with `new(default_config())` for connections to one remote peer that share a carrier profile and policy. The manager shares routes among those connections. Keep each connection's ID distinct from its current path ID and wire connection IDs.

Call `step` with a monotonic time in nanoseconds and one event. Register the initial route with `ConnectionAdded`, using the actual negotiated transport mode. Use `Pending` until the application has decided whether to grant the peer access, then deliver `AdmissionDecided`. A fixed path can be direct or relayed. Inspect `ModeDetermined` to distinguish the two.

The caller executes the returned actions. Selection alone grants no permission and records no transmission. For connections managed by [path_driver](../path_driver/README.md), check the approved carrier at issue and use the accepted datagram counts for each contact. For instance, an `OpenPath` request still needs a transport to assign an ID and validate the route. Feed the outcome back as an event. Schedule `on_timer` for `next_deadline` and recompute that deadline after each event. Deliver `ConnectionClosed` when the transport finishes.

The [topology tests](topology_laws.hirsel) use synthetic events and time. They exercise policy decisions. Confirm packet delivery and stream continuity separately with a transport.
