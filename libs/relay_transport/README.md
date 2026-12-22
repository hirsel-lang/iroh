# hirsel.ai/relay_transport

This package carries endpoint datagrams over an authenticated relay session, optionally alongside a direct UDP socket.

1. Call [relay.connect](../relay/README.md) with the same identity as the [endpoint](../../iroh/README.md). Pass the result to `attach` with the current monotonic time and `defaults()`. Match `max_mtu` to the endpoint's maximum datagram size.
2. On the listener, call `iroh.allow` for each admitted peer. On the dialer, use `relay_transport.dial` with the expected peer ID. The relay label must agree with the peer key proved in the handshake.
3. Call `drive` for relay-only traffic or `drive_udp` for both paths. A direct datagram handed to the relay-only driver counts as `NoUdp`. Treat addresses from `route` as private handles. Never publish them as reachable IP addresses. A handle expires when `forget` releases its route.
4. Inspect `fault` and `drops` separately. After a relay failure, `drive_udp` reports the fault once and subsequent calls continue serving direct traffic. To reconnect, follow [Reconnecting](#reconnecting). Call `detach` for a deliberate close.

## Reconnecting

Create `redialer(random)` beside the transport and call `redial` after each drive. It holds state only and never waits. The dial is yours, because `relay.connect` waits: run it in its own task so that `drive_udp` keeps serving direct traffic.

- On `Dial(deadline)`, start `relay.connect` with that deadline. It is returned once per attempt and replaces a dial that is still out: cancel that one and do not report it.
- When the dial succeeds, pass the login to `reattach` and then call `redialed`. The login must be for the same endpoint and canonical relay URL. When it fails, call `redial_failed` with the error.
- On `Wait(until)`, call `redial` again by that time.
- When the application sees its addresses change, call `network_changed`. The old session stays in use until `reattach`.

| Case | What happens |
| --- | --- |
| The session lived at least 16 s after its login, then failed | Dials at once, and the waits start over. |
| A dial failed, or the session ended sooner | Waits 10 ms, doubling to 16 s, less up to half as jitter. There is no attempt limit. A session that ends early continues the waits even if it answered a Ping. |
| One dial | Has 10 s for DNS, TCP, TLS and the login. |
| The relay announced a restart | Once the session ends, no dial starts sooner than `reconnect_in_ms` plus up to 250 ms of jitter. After `try_for_ms` only the usual waits apply. |
| `network_changed` | Dials at once, and ends any wait or halt except `Detached`. |
| Another session logged in with this key while a dial of ours was out | Not a halt. Our own login caused it. |
| Another session logged in with this key up to 3 minutes after we gave up on a dial | An ordinary loss, because that dial may have logged in late. Each dial explains one such loss. A dial that failed before it could log in explains none. |
| Another session logged in with this key otherwise | `Halted(Displaced)`, or two devices with one key would evict each other forever. |
| The URL, the key, the protocol version or the authorization was refused | `Halted(Refused(e))`. A repeat would be refused again. |
| The application called `detach` | `Halted(Detached)`. |

While no session is up, the transport holds datagrams for the relay: the newest 64, each for up to 3 s. The first drive after `reattach` sends them. Any others are counted as `RelayDown`, and QUIC sends their contents again. The QUIC connection survives until its idle timeout. See [when a connection ends](../../iroh/README.md#when-a-connection-ends) for what follows. `redial_after` takes the fault and restart notice of a session held outside a `Transport`.

## How the drivers share time

The combined driver alternates waits. `slice_us` limits the wait for relay input. Every drive has a deadline: the earliest of `until`, the endpoint's next timer and the keepalive's. A drive waits until then, or not at all if it finds UDP datagrams, sends or events ready. The WebSocket session reads its socket only before a deadline, though, so such drives would leave relay frames unread while direct traffic never pauses or a timer is due in every drive. Once `slice_us` passes without a full poll, the next drive polls the relay for up to 50 µs, or `slice_us` if shorter, whatever else is due. Only `until` cuts that poll short, and the next drive then owes it again. A busy UDP path and an idle relay lose about one poll per `slice_us`; this is a scheduling target, not a bound on wall-clock time. The relay-only driver applies the same rule. Setting `slice_us` to zero turns the poll off in both drivers, and the combined driver then never waits on the relay.

A caller that always passes an `until` at or before the time of the call gets no such polls: frames wait at the socket and relay Pings go unanswered. Give each drive some slack and call it again at the endpoint's deadline.

The keepalive never takes an unread answer for a missing one. Drives can be paused, or a write can block and keep them from reading, while the Pong waits at the socket behind other messages. So when a Ping is overdue, the drive first reads the relay for up to 5 ms, even past `until`, and gives the session up only if nothing arrives. Otherwise the next drive looks again.

A relay is asked sooner when the whole device seems cut off. If UDP was heard before, a datagram sent 100 ms or more later has had no answer, and the relay is silent too, the relay gets one Ping after 1 s and has 2 s to answer it, or five round trips if that is longer. Every other Ping has at least 3 s. A program that never hears UDP keeps the longer wait.

The session also replies to WebSocket-level Pings from inside its read, under the read's own deadline. A WebSocket Ping that arrives during a poll or a non-waiting read can therefore miss that deadline, and the session then fails. The relay's own Ping frames are answered under `write_ms` and are not affected.

A datagram the socket cannot send is dropped and counted as `Unsendable`: its direct address is unreachable, not permitted or of the other family, or it is too large for the interface. QUIC treats it as lost, and the relay and the other addresses carry on. This happens after a move between IPv4 and IPv6 until the old path is closed. A socket bound to an address the device has since lost gets the same answer for every destination, so bind a new one when the network changes. A socket bound to the wildcard address keeps working.

An interface with a small MTU, such as a VPN, refuses QUIC's larger size probes, so the count rises a little on each search while the connection keeps the largest size that fits. If the MTU shrinks below the size in use, QUIC returns to 1,200 bytes and searches again. An interface that cannot take a 1,200-byte datagram cannot carry QUIC at all, and only the relay can. Known gap: when an interface shrinks that far while its path has the route, short packets still pass, so QUIC may leave the path only after seconds, return to it, or stay on it. Close such a path with `iroh.close_path` to move its data to the relay at once.

Any other socket error fails the drive with `Net`. Known gap: Linux answers a blackhole route with EINVAL, which also means a bad argument, so such a route still fails every drive that sends to it, and the relay stops with it.

A relay write never holds a drive for long. All relay writes in one drive (datagram batches, a keepalive Ping and Pong replies) together wait at most `slice_us`. A message the relay has not taken by then stays posted, and later drives resume it at the byte where it stopped. No other message is written, and nothing is read from the relay, until it has gone. It has `write_ms` from its first write. After that the session faults with `Socket(Network(TimedOut))`.

While a message is posted, the combined driver keeps serving UDP and the endpoint's timers. It drops the datagrams bound for the relay and counts them as `relay_down`, and QUIC sends their contents again. The relay-only driver runs the timers and waits at most `slice_us` for the relay. It leaves later datagrams with the endpoint, so none are dropped.

The [relay tests](relay_laws.hirsel) use a local TLS WebSocket fixture. They check payloads, ECN, peer identities, admission and direct traffic after relay failure. The [partial-send tests](partial_laws.hirsel) give `drive_udp` a socket that takes all, half or none of each send while streams run to a relayed and a direct peer. They check that only the accepted prefix is committed, nothing after a gap is sent and both streams arrive intact. Another case refuses one address with each error a kernel gives for it and checks that only its datagrams are lost, while an unknown error still fails the drive. A further case refuses datagrams over a VPN's size, from the start or once larger ones are in use, and both streams must still arrive intact. In the last, the socket stops taking anything, and a relay Ping must still be answered.

The [pressure test](pressure_laws.hirsel) stops the relay reading while it sends Pings until the client's Pongs fill the TCP path. It checks for a single write timeout, accounts for committed datagrams and verifies that the direct stream resumes and reaches FIN. A second case keeps a direct peer pinging while the relay write is blocked, and checks that the echoes and the endpoint's probes stay on time. Companion laws check that successive writes share one wait, that a read wait longer than `write_ms` does not fault the next write, and that a relay-only drive returns while its write is blocked and faults at the write's deadline. The [fairness test](fairness_laws.hirsel) puts an oversize direct datagram on the socket before every combined drive and checks that each drive read it. Under that load, a relay Ping already at the socket must get its Pong, and a relayed handshake and stream must reach FIN. With nothing queued on UDP, a Ping must be answered, and busy drives must send no extra Pong. A second test drives both drivers with an `until` that has already passed while a relay Ping waits at the socket. No drive may answer it, idle or busy, and the first busy drive given time must poll and answer. A table of passed, near and distant deadlines checks that a relay read never waits past `until`, that a due timer does not deny the relay its poll, that a cut-short poll is owed again and that a zero `slice_us` never waits. The [silence tests](silence_laws.hirsel) leave a Pong unread, alone or behind 200 messages, until it is overdue and require the session to survive. They also silence UDP and the relay together, and check that a dead relay is given up in time while one that only stops reading an upload is kept. The [route tests](route_laws.hirsel) cover stale and unissued handles. The [redial test](redial_laws.hirsel) covers the reconnecting table with a hand-written clock.

The [migration tests](migration_laws.hirsel) require the `Either` profile for relay fallback. They send four 128 KiB legs on one stream over an authenticated loopback WebSocket relay, then UDP, then the relay again, and finally a new UDP path through FIN. A forwarding socket pair counts direct traffic and cuts the path with data in flight. The application explicitly closes that path to move pending data back to the relay. The tests check the peer keys, connection and stream identities, transport counters and ordered bytes. A second run moves both ends to IPv6 sockets and back in the middle of a leg. Another gives the dialer an interface too small for QUIC, before or after its direct path opens, and the relay must carry the leg. A control delivers the right bytes on a reopened stream while leaving the route on the relay and checks that both mistakes are detected.
