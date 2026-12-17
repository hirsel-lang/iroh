# Native network fixtures

The relay and sticky direct schedules adapt [iroh patchbay](https://github.com/n0-computer/iroh/tree/395220b7901c9457534049d3f16dc75652155199/iroh/tests/patchbay) relay.rs and stream-affinity.rs under the [MIT license](../../licenses/iroh-MIT). The timeout and pong tables adapt [Tailscale endpoint_test.go](https://github.com/tailscale/tailscale/blob/0d1977ca509a6d73b792a5a083b427fe9c505369/wgengine/magicsock/endpoint_test.go) under the [BSD 3-Clause license](LICENSE-tailscale).

## Pinned fixtures

| Source | SHA-256 | Native selectors under local/network_lab@1/laws |
| --- | --- | --- |
| relay.rs | `42ca3f69d8bcedf2dfe928ad8421ab651da24b2660d97084299aaeaa5e3ed74e` | `relay_udp_blocked_both`, `relay_udp_blocked_client`, `relay_udp_blocked_server`, `relay_reconnect_link_outage_client`, `relay_reconnect_link_outage_server`, `relay_reconnect_relay_restart` |
| stream-affinity.rs | `47c45f11e414492d7f2400e855d95dc9ef27b77ebbc0a972f1089652e38e0efd` | `sticky_direct_survives_outage` |
| endpoint_test.go | `19b8b9a35f8e0582708aaf4245f42b8fff7f01a50fa4e4a58cb8afcc8029398c` | `disco_ping_timeout`, `handle_pong_conn_locked` |

The relay cases replace patchbay devices and real timers with a seeded virtual router in nanoseconds. The native pair uses mutual raw-key QUIC. The relay is a simulated carrier with explicit reconnects and epochs. There is no DNS, TCP, relay login, actual server restart or backoff timing claim. Both link outages issue an additional write during the five-second outage. Both peers send on the same echo stream.

The sticky case runs a dedicated direct-only connection beside an unrestricted control connection. The native transport chooses affinity per connection. The migration law separately drives a single connection through transit, direct, silent loss, restoration and address change. Carrier checks count actual QUIC transmissions independently of route selection.

Discovery tests translate the six timeout and six pong rows into monotonic nanoseconds with explicit transaction and address matching. The relay pong models the discovery service and cannot change direct preference. The tests cover the published vectors without a discovery wire implementation.
