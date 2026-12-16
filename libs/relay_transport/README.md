# hirsel.ai/relay_transport

This package carries endpoint datagrams over an authenticated relay session, optionally alongside a direct UDP socket.

1. Call [relay.connect](../relay/README.md) with the same identity as the [endpoint](../../iroh/README.md). Pass the result to `attach` with the current monotonic time and `defaults()`. Match `max_mtu` to the endpoint's maximum datagram size.
2. On the listener, call `iroh.allow` for each admitted peer. On the dialer, use `relay_transport.dial` with the expected peer ID. The relay label must agree with the peer key proved in the handshake.
3. Call `drive` for relay-only traffic or `drive_udp` for both paths. A direct datagram handed to the relay-only driver counts as `NoUdp`. Treat addresses from `route` as private handles. Never publish them as reachable IP addresses. A handle expires when `forget` releases its route.
4. Inspect `fault` and `drops` separately. After a relay failure, `drive_udp` reports the fault once and subsequent calls continue serving direct traffic. To reconnect, pass a fresh login for the same endpoint and canonical relay URL to `reattach`. Call `detach` for a deliberate close.

The combined driver alternates waits, with `slice_us` bounding each relay wait before checking UDP. Serving both transports does not guarantee that an existing stream can migrate between them.

The [relay tests](relay_laws.hirsel) use a local TLS WebSocket fixture. They check payloads, ECN, peer identities, admission and direct traffic after relay failure. The [route tests](route_laws.hirsel) cover stale and unissued handles.
