# Direct endpoint

Create one endpoint per identity and application protocol. Use `create` for a fresh key or `from_key` for a protected key you already hold. A key with only `tls_serve` can accept connections. Dialing needs `sign(ed25519)`. Exchange only the public bytes from `id`.

A listener calls `allow` for each peer it accepts. A dialer supplies the expected ID and an explicit address to `dial`. Calling `dial` with the local ID returns `InvalidId` even if the caller supplied a different address. The returned handle for a successful dial is pending until `Connected`. Use `peer` on an admitted handle to read the identity. Withdrawing admission with `deny` also closes that peer’s accepted inbound connections.

Drive the endpoint with a UDP socket and a monotonic deadline. Bind that socket with `udp_options(base, max_mtu)` and the endpoint's `max_mtu`, so each receive slot holds a whole datagram of that size; the default 1,536-byte slot cuts anything over 1,280 bytes, path MTU probes included. Consume the appended events in order. A successful write can accept only part of its input, so retain the unsent suffix. Continue driving after requesting a close to let pending packets leave. See the [echo program](../examples/peer/main.hirsel) and [two-endpoint tests](../tests/direct/direct_laws.hirsel).

## Idle connections

Keep driving both endpoints while the application is idle. New connections request a keep-alive every five seconds, capped at one third of the negotiated idle timeout. An outgoing packet that already requires an acknowledgment can carry the check. A peer that stops responding still expires.

Call `keep_alive(mut e, None)` before dialing or accepting to disable keep-alive for future connections. To choose another interval, pass `Some(ns)` with a positive number of nanoseconds. Existing connections keep their original setting. See [the idle and loss cases](echo_laws.hirsel).

## Packet log

Packet logging is off by default and costs nothing while off. Call `set_qlog(mut e, Some(capacity))` (with `capacity` in `1..=1048576`) to record `quic.QlogEvent` entries for connections dialed or accepted from now on; pass `None` to turn recording off for future connections without affecting open ones.

Call `take_qlog(mut e, c)` on an admitted connection to drain its `quic.QlogBatch` oldest first. `batch.dropped` counts records lost when undrained events hit `capacity`, so drain periodically between drives while the connection is open (and before calling `close`). Each `PacketSent` and `PacketReceived` event carries the monotonic timestamp `at`, packet `kind`, packet `number`, multipath `path`, peer address, destination CID, wire `size`, and parsed `QlogFrame` summaries (without keys, secrets, or payloads). Flow-control waits show up as `DataBlocked`, `StreamDataBlocked`, and `StreamsBlocked` alongside peer `MaxData`/`MaxStreamData`/`MaxStreams`; packet loss and repair appear as a sent packet number missing from the peer's received log followed by a higher packet number carrying the overlapping `Stream` offset and length; path switches appear as `PathMigrated` and `PathAbandoned`. Unknown, pending, refused, and stale handles return `NotAdmitted`.

## When a connection ends

A lost path or relay session does not end a connection. It lasts up to `max_idle_ms` without any path. After `Closed`, `may_redial` says whether dialing again can help: only after `Idle` and `Reset`. Only the side that dialed should dial again, and it should space its attempts, for example with `std.retry` from 250 ms doubling to 16 s with jitter. The new connection has new streams. This package never reopens streams or sends application data again, because only the application knows what is safe to repeat.

## Multipath

Endpoints start single-path. `set_multipath(mut e, max_paths)` offers draft-ietf-quic-multipath on connections dialed or accepted afterwards, with at most `max_paths` paths, path 0 included. A connection runs multipath only when both ends offered it; `multipath_negotiated` reports which. The endpoint never picks an address by itself. The dialer calls `open_path` with an explicit address once its handshake is confirmed, and the path carries stream data only after it validates and `select_route` names it. Each end selects its own route. `close_path` abandons a path and moves its unacknowledged data, and the route when it was there, to another open path. Path 0 closes like any other once another path has validated. The last usable path cannot be closed. Refusals arrive as `Quic(Path(..))`.

These calls and `paths` act only on admitted connections. A pending dial, a refused peer, a guessed handle and a connection ended by `close` or `deny` get `NotAdmitted`, `false` or an empty list.

`route` returns the address this end sends stream data to. That is path 0's current address on a single-path connection. Under multipath it is the address of the path holding the route: the selected path, or the one the transport chose when that path closed. Acknowledgments and path probes still go to every open path. See [the multipath tests](multipath_laws.hirsel).

## Fetch a block by digest

The workspace defines a small application protocol called `hirsel/block/1`. Its wire format is independent of iroh-blobs.

1. Choose `BLOCK_ALPN` when creating both endpoints. On the server, create `blocks(max_block)` and insert the bytes with `put`. The bound applies per block. The application controls the total retained data.
2. Call `grant_read` for the admitted peer and returned SHA-256 digest. Manage the grant separately from the stored bytes. Removing a block leaves its read grants in place until `revoke_read`.
3. Give each admitted event to `block_event` and advance replies with `block_pump`. One bidirectional stream carries one request. The client sends exactly the 32 digest bytes and FIN.
4. On the client, create a `fetch` with an independent byte limit. Advance `fetch_step` between endpoint drives until success, error or a caller deadline. Use `fetch_cancel` when abandoning a pending request.

The response starts with one status byte. Status 0 carries an eight-byte big-endian length and the payload. The client checks length, digest and FIN before returning the bytes. Status 1 means denied, whether or not the digest exists. Status 2 means an authorized lookup found no block.

The [block tests](block_laws.hirsel) show concurrent reads, denial, cancellation and resource recovery using in-memory links. The [UDP tests](../tests/direct/direct_laws.hirsel) also exercise cancellation under a one-stream limit and recovery after a deadline.

## Native Wire ingress

Use one endpoint with `edge.ALPN` for Wire. Load the selected endpoint's protected identity with `iroh.from_key`. Supply approved UDP addresses and, if enabled, only the virtual address that the approved relay transport binds to the same peer. Keep the network grants and the relay URL and TLS trust in the endpoint owner. Revalidate the relay mapping before driving. A path absent from `edge.Routes`, or listed as both direct and relayed, refuses the stream.

1. The endpoint owner allocates `edge.dials(cap)`. Give the trusted sending port to Runner as `Iroh(port, pin, pairing)`. Keep the inbox with the endpoint. The pin is the selected Hub's 32-byte public ID. Pairing is an opaque reference. Only an unsealed Wire credential can cross this port.
2. On the admitted outbound connection pass a request to `edge.begin`. Drive `edge.outgoing_step` alongside endpoint events and local readiness. The request names no internal service. The stream starts with two little-endian u16 lengths followed by the pairing reference and the Wire Authorization field. Each is bounded by `std.wsock.DIAL_CREDENTIAL_MAX`. Empty pairing is invalid. The listener acknowledges admission with byte 1 before Wire traffic.
3. On an inbound bidirectional Opened event create `edge.incoming` with an absolute monotonic opening deadline. Call `edge.incoming_step` with the approved paths and a live owner check. Resolve the authenticated session for the verified key, pairing and credential. Return the current grant ID and 32-byte selection digest only for the exact authorized operation. Missing or unavailable authority returns None. Only Offer carries a dial. Bind it through the selected ingress, preserving the verified context. Check current authority again at application dispatch.
4. Drive local readiness and endpoint events in both directions. Feed matching revocation wakes using `edge.matches_wake`. A wake prompts a fresh check. The check runs even without a wake. Withdraw a single selection without closing the peer connection. Discard terminal streams on error, Finished, or true from the outbound step. Preserve the logical operation on approved path changes. The transport never resubmits an operation.

The executable examples in `edge_laws.hirsel` cover pending and active withdrawal. The relay transport's `wire_survives_loss_on_approved_paths` uses a local authenticated relay, a UDP path and a cut during transmission.
