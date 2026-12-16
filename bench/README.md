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

The run prints each client's connect time, then its upload, download and round-trip summaries,
and finally the streams and connections the server answered. A failure prints
`bench failed: <reason>` and exits with status 1. A bad flag exits with status 2.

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
on the IPv4 and IPv6 loopback addresses. The size suffixes are binary, so `1M` means 1 MiB.

```sh
hirsel check bench --frozen
hirsel test bench --frozen --rerun
hirsel run bench -- --clients 2 --streams 8 --max-streams 4 --upload-size 1M --download-size 100M
```

The [exchange library](../libs/exchange/README.md) defines the byte checks and statistics.
Use the timeout tests below to check failure behavior independently of transfer speed.

## Laws

`laws.hirsel` runs real endpoints over loopback UDP.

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

`Run.first_client` selects the misbehaving client for the regressions. `bench.plan` always sets
it to `Reports`, so the program never sets it.
