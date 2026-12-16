# iroh_transfer

A size-bounded download peer for the `iroh` endpoint. It targets the protocol of upstream
`iroh/examples/transfer.rs` in its default `download` mode with `--size`. That protocol uses ALPN
`n0/iroh/transfer/example/1` and one bidirectional stream opened by the fetcher. The stream
carries the request header, then `SIZE` bytes of `0xAB` back with FIN, and closes with
application code 1 (`done`). Both roles have only been run against each other on loopback.
No run against a stock executable has been made.

Addressing is direct UDP only. There are no relays, no address lookup and no host names.

## Identity

Each role uses a distinct Ed25519 identity. Grant a 32-byte seed as `key` so the provider can
admit the fetcher's public ID before it connects. The program keeps private material in
`Secret` and prints only the public ID in `id` mode.

Create fresh test identities outside the checkout. Run this once in the first terminal.

```sh
LAB=$(mktemp -d)
(umask 077 && head -c 32 /dev/urandom > "$LAB/fetcher.seed" &&
  head -c 32 /dev/urandom > "$LAB/provider.seed")
printf 'Test directory: %s\n' "$LAB"
```

## Running

```sh
id                                    # print this key's id and exit
provide BIND ALLOW_ID                 # admit only ALLOW_ID and serve its one download
fetch BIND PROVIDER_ID PROVIDER_ADDR SIZE
                                      # download SIZE bytes and check every byte
```

- `BIND` and `PROVIDER_ADDR` are `ip:port` or `[ip6]:port`. `BIND` may use port 0.
- Ids are 64 lower-case hex digits, upstream's display form.
- `SIZE` is a byte count with an optional `K`, `M` or `G` suffix (powers of 1024), at most
  1 GiB.

On stdout, the first line is the endpoint's id and the second is its bound address. `id`
prints only the first line. Progress and errors go to stderr.

Exit status is 0 for a checked transfer and a graceful close, 1 for a refusal or failure,
and 2 for a usage error.

Run from the workspace root in both terminals. In the second terminal set `LAB` to the
directory printed above. Set `G` in both terminals. Use the first command's public ID for
`FETCHER_ID` and the provider's first output line for `PROVIDER_ID`. Every mode requires
the listed grants. These grants restrict UDP to the two loopback ports.

```sh
G="--grant Clock --grant Random --grant Stdout --grant Stderr"
# the fetcher's id, for the provider's ALLOW_ID
hirsel run examples/transfer $G --grant "Secret:key=file:$LAB/fetcher.seed seed(ed25519)" \
  --grant 'Net=UdpBind 127.0.0.1/32 7101-7101;UdpSend 127.0.0.1/32 7100-7100' -- id
# terminal 1
hirsel run examples/transfer $G --grant "Secret:key=file:$LAB/provider.seed seed(ed25519)" \
  --grant 'Net=UdpBind 127.0.0.1/32 7100-7100;UdpSend 127.0.0.1/32 7101-7101' \
  -- provide 127.0.0.1:7100 FETCHER_ID
# terminal 2
hirsel run examples/transfer $G --grant "Secret:key=file:$LAB/fetcher.seed seed(ed25519)" \
  --grant 'Net=UdpBind 127.0.0.1/32 7101-7101;UdpSend 127.0.0.1/32 7100-7100' \
  -- fetch 127.0.0.1:7101 PROVIDER_ID 127.0.0.1:7100 5M
```

An id equal to the endpoint's own id is refused before anything is admitted or dialed.
Either side closes a failed transfer with application code 2.

## Interoperability limits

The wire format targets the size-based download in the upstream example. The local
two-process test uses Hirsel in both roles. The upstream example may print generated
keys, admit arbitrary clients or attempt port mapping, depending on its configuration.
The commands here use only the native peers. Remove the two disposable seed files and
their temporary directory after the run.

## Bounds

- At most 1 GiB per transfer.
- The provider waits 300 s for its admitted fetcher. Once dialed or accepted, the handshake
  and transfer get 120 s. After the transfer, the endpoint keeps answering for 1 s so its close
  reaches the peer.
- One connection and one request stream per run. A second connection or stream is refused.
- Payload is written in 64 KiB chunks under the endpoint's default flow-control windows
  (1 MiB per stream, 4 MiB per connection).

## Checks

- Admission:
  - The provider grants inbound admission to `ALLOW_ID` only. It never accepts all peers.
  - The endpoint gate closes any other key with code `0x1d` before the provider sees an event.
    The fetcher then reports `application close 29`.
  - The provider also requires the admitted connection's ALPN and key to match.
- Request header:
  - The request is a 4-byte big-endian length, then postcard
    `Request::Download(Length::Size(n))`, i.e. `00 00` and `n` as an unsigned LEB128 varint.
  - The provider refuses a length above upstream's 17-byte bound.
  - It also refuses `Upload`, `Length::Duration`, sizes above 1 GiB and unknown variants.
  - Unlike upstream, it refuses trailing bytes after the postcard body and non-minimal
    varints. Upstream's fetcher sends neither.
- Provider stream handling:
  - It requires a fetcher-opened bidirectional stream, and refuses any bytes after the header.
  - Like upstream's `read_to_end(0)`, it accepts the fetcher's FIN before or after the payload.
  - It succeeds only when the fetcher closes with code 1 after the payload and both FINs.
- Fetcher:
  - It checks every byte as it arrives. It refuses a wrong byte, more than `SIZE` bytes, or a FIN
    before `SIZE` bytes. On those it stops the stream and closes with code 2.
  - It sends its own FIN only after the provider's FIN and the full payload. Once that FIN is
    acknowledged, it closes with code 1 (`done`).
- Early data, a reset or stopped stream, a server-opened stream, or a close before completion
  ends the run with exit status 1.

## Tests

`laws.hirsel` holds the pure laws.

- Literal header bytes are hand-derived from postcard's encoding: sizes 0, 127, 128, 1 MiB and
  `u64::MAX`; `Upload`; and a 10 s `Duration`.
- Malformed headers are refused: a bad length, an unknown variant, truncation, overlong or
  oversized varints, and trailing bytes.
- Ids and sizes parse, and weak keys are refused.
- A seed gives the RFC 8032 test 1 id.

`loopback_laws.hirsel` drives two endpoints over real UDP on 127.0.0.1.

- Complete downloads of 0, 1 and 3145735 bytes.
- A hand-driven provider that sends a short, long or corrupt payload, each of which the fetcher
  refuses.
- A hand-driven fetcher that sends `Upload`, `Duration`, an oversized size, extra bytes or an
  incomplete header, each of which the provider refuses.
- A request sent together with its FIN is still served.
