# Native network fixtures

The relay and sticky direct schedules adapt [iroh patchbay](https://github.com/n0-computer/iroh/tree/395220b7901c9457534049d3f16dc75652155199/iroh/tests/patchbay) relay.rs and stream-affinity.rs under the [MIT license](../../licenses/iroh-MIT). The timeout and pong tables adapt [Tailscale endpoint_test.go](https://github.com/tailscale/tailscale/blob/0d1977ca509a6d73b792a5a083b427fe9c505369/wgengine/magicsock/endpoint_test.go) under the [BSD 3-Clause license](LICENSE-tailscale).

The degradation ladder and uplink switch in `degrade.hirsel` adapt patchbay [degrade.rs](https://github.com/n0-computer/iroh/blob/0d25f5fe0a96610c57eec01111424a20b246fd9c/iroh/tests/patchbay/degrade.rs) (SHA-256 `2cab36b36257fe63c883334e718ebfd1467fde950d26903921b2b2d9b241351e`) and [switch-uplink.rs](https://github.com/n0-computer/iroh/blob/0d25f5fe0a96610c57eec01111424a20b246fd9c/iroh/tests/patchbay/switch-uplink.rs) (SHA-256 `0a959893e41bed6895f6b2ab40b9e481deab10a3b253ed0312b33a53df6e723d`) under the same [MIT license](../../licenses/iroh-MIT). Their link model follows patchbay 0.8.0, MIT or Apache-2.0.

## Pinned fixtures

| Source | SHA-256 | Native selectors under local/network_lab@1/laws |
| --- | --- | --- |
| relay.rs | `42ca3f69d8bcedf2dfe928ad8421ab651da24b2660d97084299aaeaa5e3ed74e` | `relay_udp_blocked_both`, `relay_udp_blocked_client`, `relay_udp_blocked_server`, `relay_reconnect_link_outage_client`, `relay_reconnect_link_outage_server`, `relay_reconnect_relay_restart` |
| stream-affinity.rs | `47c45f11e414492d7f2400e855d95dc9ef27b77ebbc0a972f1089652e38e0efd` | `sticky_direct_survives_outage` |
| endpoint_test.go | `19b8b9a35f8e0582708aaf4245f42b8fff7f01a50fa4e4a58cb8afcc8029398c` | `disco_ping_timeout`, `handle_pong_conn_locked` |

The relay cases replace patchbay devices and real timers with a seeded virtual router in nanoseconds. The native pair uses mutual raw-key QUIC. The relay is a simulated carrier with explicit reconnects and epochs. There is no DNS, TCP, relay login, actual server restart or backoff timing claim. Both link outages issue an additional write during the five-second outage. Both peers send on the same echo stream.

The sticky case runs a dedicated direct-only connection beside an unrestricted control connection. The native transport chooses affinity per connection. The migration law separately drives a single connection through transit, direct, silent loss, restoration and address change. Carrier checks count actual QUIC transmissions independently of route selection.

Discovery tests translate the six timeout and six pong rows into monotonic nanoseconds with explicit transaction and address matching. The relay pong models the discovery service and cannot change direct preference. The tests cover the published vectors without a discovery wire implementation.

The program in `degrade/` prints one JSON row per ladder level, impaired side and seed, then the uplink switch rows. Four laws hold fixed seeds of it, with the relay's extra delay at 0 and 20 ms: an uplink switch keeps the connection whether or not the device notices it, every condition upstream requires except `very-bad-cellular` reaches a direct route, and ordinary loss does not move a direct route. `required` marks the cases upstream runs. The others are ones upstream ignores. Arguments are the relay's extra one-way delay in milliseconds, the first seed, the number of seeds, and 1 for only the ladder or 2 for only the switches. The same arguments print the same rows.

Loss is Gilbert-Elliott per datagram and rate is a token bucket, both applied in each direction of one access link. The simulated relay neither orders nor resends datagrams, unlike upstream's TCP relay. Peers are given their addresses, probes stand in for off-path challenges and each side writes 4 KiB a second so the driver has delivery to measure. Both endpoints keep alive every 5 s. Measurement is requested every 500 ms. Times are virtual and cannot be compared with upstream's wall times. The uplink switch covers upstream's 18 cases: either side moves between IPv4, IPv6 and dual-stack uplinks while the other stays dual-stack. The ladder is IPv4 only. IPv6 has the same stateful filter as IPv4 and the IPv6-only uplink has no NAT64. Each switch runs once with the old paths closed by the end that lost its addresses, and once with neither end told.
