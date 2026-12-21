# Packet relay

A carrier supplies authenticated, endpoint-bound sessions. The service forwards
one intact packet to the other endpoint of an approved pair. It never dials a
destination supplied by a packet.

## Roles

The client imports `hirsel.ai/packet_relay` with an empty authority list. Call
`installed` with the provisioned 32-byte slot, negotiated version 3 and framed
MTU. Use `frame` and `receive` over the authenticated carrier. This profile
uses tag `0x30` toward the service and `0x31` toward the endpoint, followed by
four big-endian u64 words (pool kind 1 or 2, nonzero allocation, boot and grant
ID), one ECN byte and one nonempty datagram. Both directions reject stock
Iroh frames even if the mapping slot also encodes a valid endpoint ID.

The service imports `hirsel.ai/packet_relay_service` from `service/` with
`Dir`. Give each independently funded pool a private durable directory. The
allocator must partition allowances before funding distinct services and
never restore an old directory snapshot or reuse an allocation ID. Call
`fund` once and `recover` on every start. Recovery takes the exclusive writer
lock and starts a fresh boot with no routes. On a storage failure close the
service and recover. A missing balance requires operator intervention.

## Forwarding

1. The trusted policy owner intersects limits and checks the operator and both
   endpoints' current consent. Pass those decisions to `authorize` as matching
   grants. Use positive, strictly increasing grant IDs within a pool boot.
   Endpoint aliases identify authenticated sessions. An invitation also needs a
   verified proof of possession bound to the exact bootstrap grant. These are
   local verification results. Never deserialize them from a packet. Deliver
   `provision` over the authenticated channel. Withdraw the mapping on consent
   loss, session replacement or a policy change.
2. Pass the session binding and its mapping to `enqueue`. The two independent
   cells each have one deadline and one reservation. Service control first
   on an independent writer. Times use boot nanoseconds. The rate is a byte
   ceiling per class per boot-aligned second. Each hold covers both framed
   legs and all allowed attempts. Set `control_reserve` to the required funded
   control headroom. Zero allows competition for the entire pool. Control
   admission is capped at 192 KiB even when the configured queue is larger.
3. When a writer is ready call `charge`, then resample the clock and call
   `issue` synchronously at each send. `finish` discards any remaining retry
   budget. Use zero retries for QUIC. Retry other traffic only when the prior
   attempt definitely sent nothing. Wake at `timer` or on invalidation and call `expire`. Only an
   uncharged cell held by the service can be cancelled for credit. Attempts
   and rate allowance are conservatively consumed on admission.
4. Record the returned pool deltas in order. Recovery returns its crash deltas
   before the reconciled balance. Unresolved holds become stranded and charged
   sends stay spent regardless of the eventual transport outcome.
5. Snapshot `traffic(service, mapping, source)` separately for each permitted
   sender before withdrawal, replacement or restart. Admission counts a
   successful enqueue once, including later cancellations. Issue counts
   each released attempt. Both count framed bytes on their respective leg.
   Record socket completion and application delivery independently.

Run `hirsel test libs/packet_relay/service --all -j2` from the workspace. The
constraint laws use deterministic aliases, a synthetic owner grouping for
the ASN case and a virtual clock. A rejected refresh keeps the old binding.
At the exact deadline the entry expires. After cleanup a fresh deadline is
required even though the reference cleanup test reuses an expired one.
