# Changelog

## Unreleased

- `iroh`: add `set_qlog` and `take_qlog` to enable and drain `quic`'s per-connection packet log.
- Use QUIC 4.0.0. An application that uses `quic` beside these packages moves to it too. `quic` adds events to `QlogEvent`, so a `match` that names every event needs new arms.
- `iroh.udp_options` keeps the caller's `reuse_port`. Building from source needs a compiler whose `UdpOptions` has that field.

## iroh 2.0.0, path_driver 2.0.0 and relay_transport 2.0.0

Use QUIC 3.0.0. An application that uses `quic` beside these packages moves to it too. Opening and sealing a packet no longer allocates, and a handshake takes fewer allocations. Connection behavior is unchanged.

## relay 1.0.1 and packet_relay_service 1.0.1

Relay URLs, frame types and denial lengths are read with the standard library. Every accepted and refused input is the same.

## iroh 1.0.22, path_driver 1.0.22 and relay_transport 1.0.22

Use QUIC 1.9.42, which returns a request slot in the packet that ends the reply. Connection behavior is otherwise unchanged.

## path_driver 1.0.21 and paths 1.0.1

Shorten comments. Behavior is unchanged.

## iroh 1.0.21, path_driver 1.0.20 and relay_transport 1.0.21

Use QUIC 1.9.41, which moves to bitpack 1.1.2. Connection behavior is unchanged.

## iroh 1.0.20, path_driver 1.0.19 and relay_transport 1.0.20

Use QUIC 1.9.40 so applications can share one transport with the same pacing, stream scheduling and path probe behavior.
