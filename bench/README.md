# local/iroh_bench

The `n0/iroh-bench/0` stream workload between one server endpoint and its client endpoints over
loopback UDP. Each endpoint runs in its own task on its own socket. Every client dials the server
by its key and runs its streams, with a bounded number open at once. Both sides check every byte
they receive.

## Flags

| Flag | Default | Range | Meaning |
|---|---|---|---|
| `--clients` | 1 | 1 to 32 | Client endpoints, each with one connection |
| `--streams` | 1 | at least 1 | Streams each client runs |
| `--max-streams` | 1 | 1 to 1024 | Streams a client keeps open at once |
| `--upload-size` | `0` | byte count, optional `k`, `M`, `G` or `T` suffix | Bytes a client sends on each stream |
| `--download-size` | `1G` | byte count, optional `k`, `M`, `G` or `T` suffix | Bytes the server sends on each stream |
| `--use-ipv6` | false | | Bind `::1` instead of `127.0.0.1` |
| `--max-mtu` | 1452 | 1200 to 65527 | Largest UDP payload |
| `--timeout` | 600 | 1 to 86400 seconds | The deadline for the whole run |
| `--small-requests` | 0 | 0 to 100000, nonzero needs `--clients 1` | Small exchanges a second peer runs during the bulk transfer |

The run prints each client's connect time, then its upload, download and round-trip summaries,
and finally the streams and connections the server answered. A failure prints
`bench failed: <reason>` and exits with status 1. A bad flag exits with status 2.

## Small requests under bulk

With `--small-requests N`, a second endpoint is admitted to the same server endpoint. It dials
once, waits until the bulk client has moved its first stream bytes, then runs N exchanges one
at a time. Each exchange opens a fresh stream, sends 1024 bytes of fill with its FIN and reads a
1024-byte reply to its FIN. The server checks each request and the second peer checks each
reply, as on the bulk streams. Both peers must finish exactly their planned work, and the server
must answer exactly that many bulk streams and small exchanges, or the run fails with
`bench failed: <reason>`.

The bulk client's busy window runs from the moment it first sees its stream bytes move to
the last time it sees a stream unfinished. Bytes move when the client queues an upload byte on a
stream, even before it leaves the socket, or receives a download byte. A finished stream counts
only for the bytes it carried. Streams with no upload and no download move nothing, so they open
no window: the report prints `Bulk busy: never seen moving bytes`, every exchange counts as
apart, and the second peer starts once the bulk client ends. When the bulk client first sees
bytes move in the same drive that finishes all its streams, the window is empty rather than
ending before it starts.

The window covers the time the bulk client had unfinished work. It does not guarantee that bulk
bytes were crossing the socket at every moment inside it, for example while the client waits for
an acknowledgement or for the server's reply. Every task reads the same monotonic clock, so an
exchange runs under bulk only when it opened at or after that start and its reply ended at
or before that end. The classification uses no speed thresholds. An exchange that crosses
an edge counts as partly under. One that lies wholly outside the window counts as apart.

Latency is reported only for the under and apart groups. Partly under exchanges are counted but
never feed a latency. A run where no exchange lay wholly inside the window prints `No overlap:`
instead of a latency under bulk. It still succeeds, because the bytes and counts were right, but
it gives no contention evidence.

The report prints the bulk window, the three counts, and the mean and nearest-rank P50, P90,
P95, P99 and P100 of the under and apart groups with their sample counts. P100 is the largest
sample. A lower quantile resolves only when a sample lies above it. Otherwise it would just be
the largest sample, so it prints as `unresolved, needs <n> samples`. P50 needs 2 samples, P90
10, P95 20 and P99 100.

```sh
hirsel build bench --release --frozen --package-store vendor -o iroh-bench
./iroh-bench --small-requests 300 --download-size 256M
```

These numbers describe one loopback run. They are not a qualified comparison.

## Deadline

The run takes one monotonic deadline at its start: the start time plus `--timeout`. Every wait
ends by that deadline. This covers the wait for each endpoint's key, the go to dial, the
handshake, the streams and the server's drive loop. A client still running two seconds after the
deadline is cancelled, and so is the server. The run then joins every task, so none outlives the
run. The check adds one clock comparison per 20 ms drive slice and leaves the measured sections
as they were.

Each client reports its key on its own channel and holds the only sender until it ends. If a
client ends before reporting, its channel closes, and the run stops at once with
`client <i> ended before reporting its key`. It does not wait for the deadline. A run that
reaches its deadline fails with a message naming where it was. It may have been waiting for
endpoints to start, in a handshake, with streams in flight, or cancelling a task that had not
ended.

## Running

Run from the workspace root with a Hirsel 0.6 kit. The program grants UDP access only
on the IPv4 and IPv6 loopback addresses, and file access below the working directory. The size suffixes are binary, so `1M` means 1 MiB.

```sh
hirsel check bench --frozen
hirsel test bench --all --frozen --rerun --grant Clock --grant Random --grant Tasks --grant Net
hirsel run bench --frozen --package-store vendor -- --clients 2 --streams 8 --max-streams 4 --upload-size 1M --download-size 100M
```

The [exchange library](../libs/exchange/README.md) defines the byte checks and statistics.
Use the timeout tests below to check failure behavior independently of transfer speed.

## Mixed traffic

`--scenario` runs one case of the shared mixed-traffic file instead, hirsel.perf.mixed/1. Two
endpoints, each in its own unit, share one connection. Its bulk streams start, slow down, stop
and end when the case says, beside small calls on the same connection. This differs from
`--small-requests`, whose exchanges run on a second peer's connection.

```sh
hirsel build bench --release --frozen --package-store vendor -o mux
./mux --scenario scenario.json --case budget --trace trace.json
```

Time only a `--release` build. `hirsel run` makes a development build, which is much slower.

The scenario file and the judge that reads the trace are in `tools/perf/portable/mixed` of the
Hirsel repository. Paths are relative to the working directory. `--server-address` picks the
loopback address the server binds, so that a private network namespace can delay each direction
on its own. `--revision` goes into the trace.

- The exit status is 0 for a complete run, 1 for a run that broke or left an incomplete record, 2
  for a usage error and 3 for a case that does not apply to QUIC. Simulated cases are not built
  yet and exit 1. An incomplete record is still written.
- A case with a receive budget gives the connection that window, one stream half of it, and a send
  queue of twice it. A case without one runs `iroh.defaults`.
- The client measures the round trip before the start. The trace says `emulated-wan` only if that
  is within a tenth of the case's, and otherwise `loopback`, which the judge reports as a check of
  the driver and not a result.
- Each socket asks for 4 MiB buffers and keeps the host's default if `net.core.rmem_max` or
  `net.core.wmem_max` is lower. With the default, a fast run loses datagrams in the receiver's
  socket, which `RcvbufErrors` in `/proc/net/snmp` counts.
- `received` and `discarded` are known only for a stream read to its end. The endpoint does not
  report credit, buffer or blocked-time figures, so these are null.

## Laws

`laws.hirsel` and `mux_laws.hirsel` run real endpoints over loopback UDP.

- `one_stream_moves_exact_bytes_both_ways` and `thirty_two_streams_per_client_on_two_clients`
  check that conforming runs move exactly the configured bytes.
- `wrong_download_content_is_refused`, `short_download_is_refused` and
  `wrong_upload_content_closes_the_connection` are the negative controls. A side that breaks the
  exchange is refused.
- `client_ending_before_its_key_is_named` covers client 0 of 2 ending before it reports its key.
  The run fails with `Silent(0)` well inside its deadline.
- `client_never_reporting_its_key_times_out` covers client 0 of 2 never reporting and waiting
  until it is cancelled. With a 1 s limit, the run fails with `TimedOut(Start)`. It cancels and
  joins that client and returns between 1 s and 6 s.
- `only_spans_inside_the_bulk_window_count_as_under_bulk` and
  `a_percentile_needs_a_sample_above_it` check the classification and quantile resolution on
  fixed values, independently of how fast anything runs.
- `small_exchanges_under_a_held_bulk_transfer_all_count` is the positive control on real UDP.
  The bulk client stops reading once its 8 MiB download starts, until the second peer ends, so
  all 40 exchanges must count as under bulk.
- `small_exchanges_after_the_bulk_transfer_show_no_overlap` is the serial control. The second
  peer starts only after the bulk client's task has ended, so all 20 exchanges must count as
  apart and the report must say `No overlap:`.
- `empty_bulk_streams_open_no_busy_window` is the empty-stream control. Six bulk streams carry
  0 bytes each way, so the bulk client must record no first moved bytes and no busy time. All 8
  checked exchanges must count as apart, none under or partly under, and the report must say
  `No overlap:`.
- `wrong_small_reply_content_is_refused` and `small_requests_need_one_bulk_client` refuse a bad
  reply and a plan with two bulk clients.
- `broken_runs_are_refused` accepts the record of a short mixed run. It refuses one with a stream
  on another connection, an unfinished last phase, or bytes that do not add up, and a run in which
  nothing overlapped.

`Run.first_client` selects the misbehaving client for the regressions. `bench.plan` always sets
it to `Reports`, so the program never sets it. Likewise `Small.begin` and `Small.bulk_holds` are
controls: `bench.contend` leaves them at `WithBulk` and `false`.
