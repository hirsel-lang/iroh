# Multipath 1-RTT packet keys

`hirsel.ai/path_keys` keeps the 1-RTT packet keys of a QUIC connection that negotiated multipath (draft-ietf-quic-multipath §§2.4, 2.5). It takes a `QuicMultipath` schedule after `schedule.application` and never hands out the schedule or any secret.

Every path seals with its own sealer, issued from the connection's current send key for that path ID. Each path keeps its own packet numbers. The path ID is part of the nonce, so different paths can use the same numbers under one key. Path 0 produces the same bytes as single-path QUIC.

A key update applies to the whole connection. `initiate`, or `maintain` once `update_at` is reached, moves every path to the next send key. This waits until the handshake is `confirm`ed and `acknowledged` reports an ACK of a packet sent under the current key, and is refused while the peer has not yet answered the last update. A receive update commits only after a packet under the next key authenticates, and the endpoint then answers with its own send update. The previous receive key stays until `discard_at` (`now + retain`, three times the largest PTO across paths). An old-phase packet uses it only when its number is below the first new-phase number seen on the same path.

The RFC 9001 §6.6 limits are kept as they are: AES-GCM updates at 2^22 seals and stops at 2^23, and ChaCha20-Poly1305 allows 2^36 failed opens. `narrow_limits` can only lower them. Once the confidentiality limit is reached nothing more is sealed. `transport_code` gives the close code: KEY_UPDATE_ERROR or AEAD_LIMIT_REACHED. Any refused open delivers no plaintext.

The [laws](laws.hirsel) run real RFC 8448 schedules on both ends against independently computed ciphertexts.
