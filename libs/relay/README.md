# hirsel.ai/relay

Open a verified WebSocket session for `iroh-relay-v3`. Supply the trust policy, a protected Ed25519 signing key for the endpoint and a single monotonic deadline to `connect`. The client checks the selected protocol before it signs the relay challenge.

Use `target` to inspect both URLs before connecting. For example, `https://example.com/prefix` binds the signature to the canonical base `https://example.com/prefix/` and opens `wss://example.com/prefix/relay`. The client rejects plaintext, user information, query strings, fragments, dot segments and port zero. Use ASCII DNS names or address literals.

Pass the returned session to [relay_transport](../relay_transport/README.md) to drive an endpoint. The session can already contain datagrams buffered after login. Relay login authenticates the endpoint to the relay. The application still decides which remote peers may connect.

[URL cases](url_laws.hirsel) and [handshake tests](handshake_laws.hirsel) include a wrong URL, denied access, failed protocol negotiation and a silent relay.
