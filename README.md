# iroh for Hirsel

A native Hirsel endpoint for applications that know a peer's public key and have a route to it. The wire target is iroh 1.7.0. This workspace is under development. Compatibility with stock peers and performance relative to Rust remain unqualified.

## Building offline

The `vendor` directory includes [QUIC 3.0.2](https://github.com/hirsel-lang/quic/tree/cbc5d9549c18eded3e7f89311e320b1fa275569b) and its locked dependencies.
The endpoint, relay transport, examples and tests share its exact root. Run
`hirsel test tests/direct --all --frozen --package-store vendor --grant Clock --grant Random --grant Tasks --grant Net` to exercise the UDP endpoint.
The multipath and path key packages have independent workspace roots. Select each by directory.

## Direct connections

The endpoint ID is the peer's 32-byte Ed25519 public key. Exchange it through a trusted channel. An address tells the dialer where to send packets. The expected ID tells it whose proof to accept. On the listening side, grant an ID access to the chosen application protocol before exchanging data. Keep resource-specific checks such as permission to read an object in the application.

The initial profile uses one UTF-8 application protocol per endpoint, QUIC v1 and mutual TLS 1.3 raw public keys. It requires X25519MLKEM768 with AES-256-GCM/SHA384. This limits interoperability to peers that support the hybrid exchange. Full handshakes avoid an early-data replay policy. There is no implicit public discovery service.

See [the endpoint and block protocol](iroh/README.md) for admission, packet logging, bounded reads and cancellation. See [the two-terminal example](examples/peer/README.md) for running the dialer and listener on explicit loopback ports.

For an echo, agree on `iroh-example/echo/0`. The client writes `Hello, world!` and finishes the stream's send side. The server echoes the request through EOF and finishes its send side. The client must receive the entire response and EOF before closing. Continue driving the endpoint so the close can leave the socket.

For a checked download, follow the [transfer example](examples/transfer/README.md). It serves a single request from a preapproved peer and verifies the requested byte count, content and stream completion on loopback. Its size-based transfer protocol is separate from the benchmark protocol.

## Relay connections

Use [relay](libs/relay/README.md) to sign in over a verified WebSocket. The [transport](libs/relay_transport/README.md) drives the endpoint over that session alone or alongside UDP. Inbound grants still apply. The local tests use a relay fixture and two native endpoints.

Keep the default transport limits in `iroh.defaults()` (`window`: 4 MiB, `stream_window`: 1 MiB, `send_bytes`: 1 MiB) on relayed paths; do not raise them to 16 MiB when the relay path can experience packet loss. Over a 150 ms relay with 0.1% loss across three mixed bulk-and-RPC workloads (36 pairs, 99,000 calls per limit), 16 MiB limits lost 6 of 36 sessions and failed 28.4% of calls (10 of 36 and 43.3% in an earlier run), whereas the default limits lost 0 of 36 sessions and failed 0.77% of calls (1.5% in the earlier run).

## Tests and benchmarks

Use a Hirsel 0.6 development kit with the standard library and workspace support. The [workspace manifest](hirsel.hdata) lists integrated members. To discover the available test definitions, run `hirsel test . --all --workspace --list --frozen --package-store vendor`. Run a package with `hirsel test DIR --all --frozen --package-store vendor` or select a specific definition with `hirsel test . --all --workspace --frozen --package-store vendor --exact DEFINITION`. A listing shows coverage available to run. Check executed test bodies and exit status separately.

See the [relay isolation checks](tests/relay_isolation/README.md) for the frozen client builds and the missing-import refusal.

The [benchmark driver](bench/README.md) uses `n0/iroh-bench/0`. Compare identical upload and download lengths, stream concurrency, crypto, MTU, flow control, CPU allocation and network conditions. Keep cold connection establishment separate from warm transfers. Report receiver-verified bytes, elapsed time and CPU cost together. A local two-endpoint run exercises the driver. Speed comparisons require a separately measured reference endpoint.

See [third-party notices](NOTICES.md) for the source revisions and license terms.
