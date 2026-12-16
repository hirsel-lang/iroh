# hirsel.ai/exchange

Use this library for the `n0/iroh-bench/0` stream protocol. The [driver](../../bench/README.md) supplies the sockets, tasks and clock. Both peers must agree on each direction's byte count in advance. No length or command precedes the payload.

On each bidirectional stream the client sends the upload and FIN. After checking that direction through FIN, the server sends the download and FIN. Every byte is `0xab`.

- Give `outgoing` the configured length. For each `piece`, write the requested prefix of the reusable `block` with the returned FIN flag. Call `wrote` with the number accepted by the stream. A zero-length direction still requires one FIN.
- Give `incoming` the expected length. Call `accept` on reads in order with the arrival time in monotonic nanoseconds. Call `end` on FIN. A corrupt byte, excess data or early FIN invalidates the run.
- Use `record` for completed transfers. Set `Stats.total_ns` to the elapsed wall time shared by the streams. Adding the overlapping durations inflates the denominator. The report uses nearest-rank quantiles and retains samples per stream.

[Tests](laws.hirsel) cover the wire contract, size parser and statistics.
