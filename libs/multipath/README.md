# Multipath and NAT traversal wire formats and path-ID/CID registry

`hirsel.ai/multipath` handles extension parameters, frames, and bounded per-path connection ID and path-ID state for the noq 1.7.0 wire format. It can be used without the endpoint or relay packages and does not claim live transport integration on its own.

For transport parameters, use `config_params` and `validate_local_offer` before encoding. A QUIC parser that already walks the full parameter list can pass individual bounded values to `decode_parameter_value`. The caller must enforce uniqueness across all parameters in that case. Use `decode_parameters` when parsing a whole parameter block.

Run `negotiate` with both offers, the local role and both connection ID lengths. A peer can omit multipath. NAT traversal requires multipath and both peers' NAT traversal offers. Use the resulting directional limits when allocating state.

For each frame, decode within its packet bounds, then validate the role, space and negotiated limits before applying any effects. Advance by the returned consumed length. Use `decode_frame_into` for a reusable ACK range buffer. Apply the corresponding send validation before encoding.

## Path-ID and connection-ID registry

For negotiated multipath connections (`negotiated.multipath != None` with non-zero CIDs), `PathCidRegistry` manages path-ID allocation, abandoned path-ID non-reuse across epochs (`PathIdRangeSet`), peer remote CID windows (`RemoteCidQueue`), local CID issuance demand and lifetime rotation, CID-to-path resolution, and queued multipath control frames (`MAX_PATH_ID`, `PATHS_BLOCKED`, `PATH_CIDS_BLOCKED`, `PATH_NEW_CONNECTION_ID`, `PATH_RETIRE_CONNECTION_ID`) with acknowledgement and loss retransmission.

- Construct with `registry_new` and `registry_default_config`. Single-path connections and zero-length CIDs are refused.
- The caller retains ownership of CID generation and stateless reset token derivation (for example, steered QUIC CID issuance): poll `next_cid_need` and supply concrete CIDs and reset tokens with `supply_local_cid` (or `register_preissued_path0_cid` for handshake-issued path-0 CIDs).
- Hot lookups (`resolve_local_cid_slice`, `resolve_local_cid_key`, `active_remote_cid`, `is_path_open`, `is_path_abandoned`, `has_pending_control_frames`, `next_cid_retirement_at`) are `noalloc`.
- Feed inbound 1-RTT frames via `on_recv_wire_frame` or `on_recv_frame`, serialize outbound control frames via `write_control_frames`, and report packet outcomes with `on_control_frame_acked` / `on_control_frame_lost`.
- Drive path lifecycle with `allocate_path_id` (client), `accept_remote_path` (server), `require_remote_cid_for_send`, `switch_remote_cid`, `reserve_remote_cid`, `set_max_concurrent_paths`, `abandon_path`, `discard_remote_cids`, `discard_path`, and `on_cid_timeout`.

The [wire tests](laws.hirsel) and [registry tests](registry_laws.hirsel) cover literal byte vectors, truncated inputs, role/space/limit refusals, CID rotation, path-ID non-reuse across epochs, and control-frame ack/loss recovery. Packet protection, recovery, socket I/O and route selection belong to the transport that calls this library.
