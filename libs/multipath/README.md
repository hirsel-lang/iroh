# Multipath and NAT traversal wire formats

`hirsel.ai/multipath` handles extension parameters and frames for the noq 1.7.0 wire format. It can be used without the endpoint or relay packages.

For transport parameters, use `config_params` and `validate_local_offer` before encoding. A QUIC parser that already walks the full parameter list can pass individual bounded values to `decode_parameter_value`. The caller must enforce uniqueness across all parameters in that case. Use `decode_parameters` when parsing a whole parameter block.

Run `negotiate` with both offers, the local role and both connection ID lengths. A peer can omit multipath. NAT traversal requires multipath and both peers' NAT traversal offers. Use the resulting directional limits when allocating state.

For each frame, decode within its packet bounds, then validate the role, space and negotiated limits before applying any effects. Advance by the returned consumed length. Use `decode_frame_into` for a reusable ACK range buffer. Apply the corresponding send validation before encoding.

The [tests](laws.hirsel) include literal byte vectors, truncated inputs and role and limit checks. Packet protection, recovery, connection ID routing and route selection belong to the transport that calls this library.
