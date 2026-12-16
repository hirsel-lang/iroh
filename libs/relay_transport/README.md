# hirsel.ai/relay_transport

This package carries endpoint datagrams over an authenticated relay session, optionally alongside a direct UDP socket.

1. Call [relay.connect](../relay/README.md) with the same identity as the [endpoint](../../iroh/README.md). Pass the result to `attach` with the current monotonic time and `defaults()`. Match `max_mtu` to the endpoint's maximum datagram size.
2. On the listener, call `iroh.allow` for each admitted peer. On the dialer, use `relay_transport.dial` with the expected peer ID. The relay label must agree with the peer key proved in the handshake.
3. Call `drive` for relay-only traffic or `drive_udp` for both paths. A direct datagram handed to the relay-only driver counts as `NoUdp`. Treat addresses from `route` as private handles. Never publish them as reachable IP addresses. A handle expires when `forget` releases its route.
4. Inspect `fault` and `drops` separately. After a relay failure, `drive_udp` reports the fault once and subsequent calls continue serving direct traffic. To reconnect, pass a fresh login for the same endpoint and canonical relay URL to `reattach`. Call `detach` for a deliberate close.

The combined driver alternates waits. `slice_us` limits the wait for relay input. Each relay write has its own `write_ms` deadline, and the driver cannot serve UDP during that wait. Several writes can occur in one drive. In the loopback pressure test a write succeeded near its deadline and the next timed out, so UDP waited about twice the configured write timeout. This observation gives no upper bound for a whole drive.

The [relay tests](relay_laws.hirsel) use a local TLS WebSocket fixture. They check payloads, ECN, peer identities, admission and direct traffic after relay failure. The [partial-send tests](partial_laws.hirsel) give `drive_udp` a socket that takes all, half or none of each send while streams run to a relayed and a direct peer. They check that only the accepted prefix is committed, nothing after a gap is sent and both streams arrive intact.

The [pressure test](pressure_laws.hirsel) stops the relay reading while it sends Pings until the client's Pongs fill the TCP path. It checks for a single write timeout, accounts for committed datagrams and verifies that the direct stream resumes and reaches FIN. The [route tests](route_laws.hirsel) cover stale and unissued handles. Serving two peers on different transports does not demonstrate migration of a single stream.
