# Direct endpoint

Create one endpoint per identity and application protocol. Use `create` for a fresh key or `from_key` for a protected key you already hold. A key with only `tls_serve` can accept connections. Dialing needs `sign(ed25519)`. Exchange only the public bytes from `id`.

A listener calls `allow` for each peer it accepts. A dialer supplies the expected ID and an explicit address to `dial`. Calling `dial` with the local ID returns `InvalidId` even if the caller supplied a different address. The returned handle for a successful dial is pending until `Connected`. Use `peer` on an admitted handle to read the identity. Withdrawing admission with `deny` also closes that peer’s accepted inbound connections.

Drive the endpoint with a UDP socket and a monotonic deadline. Bind that socket with `udp_options(base, max_mtu)` and the endpoint's `max_mtu`, so each receive slot holds a whole datagram of that size; the default 1,536-byte slot cuts anything over 1,280 bytes, path MTU probes included. Consume the appended events in order. A successful write can accept only part of its input, so retain the unsent suffix. Continue driving after requesting a close to let pending packets leave. See the [echo program](../examples/peer/main.hirsel) and [two-endpoint tests](../tests/direct/direct_laws.hirsel).

## Idle connections

Keep driving both endpoints while the application is idle. New connections request a keep-alive every five seconds, capped at one third of the negotiated idle timeout. An outgoing packet that already requires an acknowledgment can carry the check. A peer that stops responding still expires.

Call `keep_alive(mut e, None)` before dialing or accepting to disable keep-alive for future connections. To choose another interval, pass `Some(ns)` with a positive number of nanoseconds. Existing connections keep their original setting. See [the idle and loss cases](echo_laws.hirsel).

## Fetch a block by digest

The workspace defines a small application protocol called `hirsel/block/1`. Its wire format is independent of iroh-blobs.

1. Choose `BLOCK_ALPN` when creating both endpoints. On the server, create `blocks(max_block)` and insert the bytes with `put`. The bound applies per block. The application controls the total retained data.
2. Call `grant_read` for the admitted peer and returned SHA-256 digest. Manage the grant separately from the stored bytes. Removing a block leaves its read grants in place until `revoke_read`.
3. Give each admitted event to `block_event` and advance replies with `block_pump`. One bidirectional stream carries one request. The client sends exactly the 32 digest bytes and FIN.
4. On the client, create a `fetch` with an independent byte limit. Advance `fetch_step` between endpoint drives until success, error or a caller deadline. Use `fetch_cancel` when abandoning a pending request.

The response starts with one status byte. Status 0 carries an eight-byte big-endian length and the payload. The client checks length, digest and FIN before returning the bytes. Status 1 means denied, whether or not the digest exists. Status 2 means an authorized lookup found no block.

The [block tests](block_laws.hirsel) show concurrent reads, denial, cancellation and resource recovery using in-memory links. The [UDP tests](../tests/direct/direct_laws.hirsel) also exercise cancellation under a one-stream limit and recovery after a deadline.
