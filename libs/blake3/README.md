# BLAKE3

`hirsel.ai/blake3` is a standalone library with no package dependencies. Use `hash` for a 32-byte digest or `hash_inline` for an inline result. `keyed_hash` takes an exact 32-byte key. `derive_key` takes context bytes followed by input bytes. Keep the context fixed and specific to the protocol.

For a stream, initialize with `start`, `start_keyed` or `start_derive_key`. Pass fragments to `add` or half-open ranges to `add_slice`. The order and contents of bytes determine the digest regardless of fragment boundaries. `finish_inline` reads a snapshot and lets the caller keep appending. `reset` clears the message and retains the mode and key.

For variable-length output, `finish_xof` returns a reader. `set_xof_position` seeks in bytes. `fill_xof` writes into an existing slice and returns false without changing the destination or advancing the reader if the range is invalid. `read_xof` appends to a growable buffer.

The [tests](laws.hirsel) use [known answers](vectors.hirsel) for all three modes, including tree and chunk boundaries, streaming checkpoints and output longer than a single block. See [notices](NOTICES.md).
