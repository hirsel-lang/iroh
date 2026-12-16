# Relay messages after login

Use one binary WebSocket message per frame. Pass the selected protocol version and a reusable `IdCache` to `decode_relay`. A relay implementation reads the opposite direction with `decode_client`. Keep the original message alive while using its ID offsets and payload spans. An ID in a frame is a routing hint. Authorize the peer using its authenticated QUIC identity.

The client-to-relay limit of 65,536 bytes includes the type. The reverse limit applies to the body after the type. Enforce the separate 1 MiB WebSocket limit in the caller.

For `Datagrams`, iterate from zero up to, but excluding, `datagram_count(batch)` and pass each `datagram_at` span to the transport. An empty batch yields no work. Keep the final short segment intact. Treat a full recipient queue as possible packet loss even without a status message.

For a run of outgoing packets to one peer, call `open_batch`, then `add_datagram` for each packet. On `Ok(false)`, close and send the current batch, then retry that packet in a fresh batch. Handle errors separately. Call `close_batch` before sending the last message so one packet uses the single-datagram format.

See [wire fixtures and limit checks](laws.hirsel) and [notices](NOTICES.md).
