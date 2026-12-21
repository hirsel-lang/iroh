# Path driver

Give each ordered peer pair, policy and carrier profile its own QUIC endpoint, dial counter and serialized writer. Each poll checks the QUIC origin of every datagram against the bound connection. Foreign, closing or stateless traffic leaves the entire batch unsent. The caller owns sockets, grants, authentication, confirmation and quota. The driver has no discovery or service defaults.

## Carrier policy

Bind each purpose to its approved context and profile. `Either` permits direct and transit contacts. `DirectOnly` excludes transit even when the contact is listed. The `paths` selector ranks candidates. Only the driver checks each QUIC destination against `Approval` and records accepted datagrams through `committed`. Use `traffic` for actual carrier counts and `Scope` for the purpose, grant epoch, reservation and generation checks at issue.

## Driving a connection

1. Call `start` before dialing. A new attempt supersedes the pending generation. Cancel a retired attempt. After QUIC connects, `bind` consumes that generation and compares the proven raw peer key and handshake address with the approved contact set. Use absolute boot nanoseconds for first send and exclusive expiry. The authority owner computes the earlier of the original confirmation deadline and any use deadline, refusing overflow. Never recompute that deadline on retry.
2. Feed `receive` ticks and inbound packets. Pass separate boot and monotonic readings. Only the latter drives QUIC timers. Pass newly acknowledged, profile-sized delivery to `progress`. Healthy promotion needs three distinct observations, a second, two RTTs and a gain after switching cost. A stalled extra path is abandoned after switching so QUIC can move unacknowledged bytes. A socket write or a successful small probe cannot stand in for delivery.
3. For direct UDP use `flush`. Honor a pacing deadline before reentering with current scope. For other carriers pair each `poll` with `committed` for exactly the accepted prefix. Recheck permissions for every leg at issue. A virtual transit address is never a direct UDP destination. Use separate endpoints for restricted and unrestricted streams, since QUIC chooses routes per connection. Never submit the same application effect again on loss.
4. Call `retire` for withdrawal. Observe `active` for the terminal generation. A fresh session requires fresh approval. Transport liveness and probe trust never renew a grant.

Enable multipath and NAT traversal with `quic.set_multipath` and `quic.set_nat_traversal` before connecting or accepting. Bound the received frame queue. The server queues approved address changes through `quic.send_nat_frame`. The client calls `begin_round` with its approved local address. The driver requires both handshake offers and drains the connection’s authenticated controls in order before probing or accepting a response. Leave that queue to the driver. A local enqueue alone cannot make an address usable. Only approved direct addresses can become candidates.

The caller transmits the returned control frames. Use `probe` and `response` on the client and `reach_probe` and `reach_response` on the server. Drain probes until `None` with a fresh challenge per send, then wake on new controls or the boot deadline from `traversal_timer`. The server consumes reach-outs automatically. Use `take_reach_out` only for optional notifications. Either peer can send the first probe. A matching response retires outstanding retries for its destination. A later round invalidates earlier challenges. Only the client opens a path, which QUIC validates independently. Connections without mutual offers can continue on a permitted fixed path.

## Observations

Use one guard per connection generation. `install` rotates to an independently funded reservation without resetting the admission serial. The reservation owner excludes reuse. `acquire` rechecks the full current binding and budget and holds a lease against withdrawal through the syscall. Returning None refuses before admission. The guard samples boot time after acquisition. Read `pending` before `finish` to retain the admission record. Correlate serials within their context and connection generation. A failed or partial write has an independent `LegWrite`. Missing completion is ambiguous and remains charged. `shutdown` fences every session on that generation before draining. The nomination records define correlation only.

For `evidence`, the caller binds request and context aliases immutably to the full command, ordered peers and incarnations, profile, revisions and local boot. Supply ordered directed leg keys and measured dependencies, including shared failure domains. Keep bootstrap and established use separate. Use only a comparable boot clock. Missing or partial coverage is unknown. The consumer checks the original command and residual capacity. Completion cost uses a separate join of transport, service and demand measurements for a matching window.

## Completion measurements

Call `critical_path` at use for one target, verified context, place and caller class. Bind the approved request alias to the exact command, reviewed path and complete 30 s window. Pass the full ordered list of directed legs from that review, including required service, store and front steps. Number stages, parallel branches within each stage and serial steps within each branch from zero without gaps. Use distinct leg IDs. Each step corresponds to the coverage row at the same index. Independently validate any other peer contexts with their own drivers.

Supply intervals in the same boot clock domain as the window and current time. Use newly delivered application bytes over the transfer interval, excluding framing and retransmissions. Mark whether the measured queue delay is already included. Use a zero-length interval only for measured zero or known absence. Omit a row for missing transport data and use `None` for missing workload or service data. Keep the original timestamps. The oldest component end time and the coverage measurement must both be fresh under the leg's age limit.

The estimator callback receives a complete cost input per step and returns nanoseconds. Use the consumer's existing completion estimator. A saturated estimate or invalid input leaves the price unknown. Obtain survival evidence separately with `evidence` when price is unavailable. The consumer owns demand counts, cross-clock projection, role requirements, aggregation and ranking.

## Witness path history

Use a separate watch on each directed hop of an outstanding probe. Bind both context aliases and connection generations to the verified ordered peers. Preserve the controller epoch, window, slot revisions and incarnations. Start each watch before submitting that hop and finish it at the matching answer or timeout, before consuming the verdict. The two local boot clocks are independent.

Supply complete typed dependencies with `observe_underlay` for each approved contact, including shared failure domains and excluding only the tested target. Keys must identify the same dependency throughout the compared snapshot. Report changes synchronously, including changes under the same address. Pass `None` on any coverage gap. Use an empty list only for a known direct leg without relevant dependencies. The driver cannot derive physical independence from an address or from a successful probe.

`begin_watch` and `end_watch` delimit the observed interval. The driver records selection changes, underlay updates and alternate contacts from accepted transmit prefixes and approved inbound packets. Pass the issue boot time and QUIC monotonic time separately to `committed`. Each `intervals` row carries the selected path identity. Off-route observations are instantaneous and conservative, including validation traffic. A transmission alone cannot attest to a probe or authenticate a reply.

Call `transit` with the original probe and hop for each history. It returns the union in first-seen order, or `None` if any span is unknown. Use `None` on missing histories or watch errors too. The history retains up to 64 changes per watch and 64 distinct dependencies per projected hop. Exceeding either limit makes the projection unknown. Supply both projections to the outstanding probe before its answer. The consumer checks authenticated results, actual probe issuance, freshness, independence and the decision policy.

Use `traffic` to read cumulative counters per approved contact and connection generation. Snapshot each contact separately across migration. Output `datagrams` and `bytes` count only the prefix accepted by `committed`. Input `received_datagrams` and `received_bytes` count packets admitted to QUIC, including duplicates. Empty or out-of-bounds inputs are unauthorized and inputs over the contact MTU return `Unsupported`. Neither contributes traffic. Keep independent application delivery evidence and outer relay framing charges.

### Joining checked witness legs

Use `observe_path` on each authenticated primary before `begin_probe_leg`. At issue, pass the outstanding probe, hop, reviewed command and directed leg key separately from the measured row. The same context, slot, session, generations, snapshot and policy must remain current. Each owner starts before sending its hop and ends at its own answer or timeout.

Drain `take_observations` after each receive with the original clock pair. Report every dependency change synchronously through `observe_probe_leg`, including a change behind an unchanged destination. Pass `None` on loss of coverage. A later report cannot repair an earlier gap. Never use an ACK to infer a dependency or a timeout to infer packet loss. A new path generation or unreviewed alternate contact invalidates this single-leg binding.

Call `finish_probe_leg` before using the verdict. Pass the resulting optional histories to `probe_transit` in controller-to-witness and witness-to-target order with the original probe. Its two optional lists retain first-seen order and type tags. Give both lists to the outstanding probe's owner before the authenticated answer. Keep an absent list unknown. The consumer owns issuance correlation, independence checks and majority decisions.
