# iroh_peer

A direct echo peer for the `iroh` endpoint. It targets the upstream
`iroh/examples/echo-no-router.rs` protocol using ALPN `iroh-example/echo/0`, one
bidirectional stream, `Hello, world!` with FIN from the dialer, and the same bytes with FIN
back. It has only been run against itself; no run against a stock peer has been made.

The caller supplies the peer ID and address. The example uses direct UDP only.
Each run generates a fresh identity. Its private key stays inside the endpoint and is never
printed, logged or written.

## Running

```sh
listen BIND          # admit one peer id, echo its first stream, wait for its close
connect BIND PEER    # dial PEER expecting the peer id, send the message, check the echo
```

`BIND` and `PEER` are `ip:port` or `[ip6]:port`. Host names are refused. `BIND` may use port
0, and the bound address is printed.

On stdout the peer prints its own id (64 lower-case hex digits, the upstream text form) and
then its bound address. It then reads the other side's id from stdin as one line. That line
must be the only stdin input and is at most 66 bytes. Progress and errors go to stderr.
Exit status 0 means a checked echo and a clean close, 1 a refusal or failure, 2 a usage error.

Network authority is granted at launch and should name only the lab addresses. For
example, use two terminals on loopback.

```sh
# terminal 1
hirsel run examples/peer --grant Clock --grant Random --grant Stdin --grant Stdout \
  --grant Stderr --grant 'Net=UdpBind 127.0.0.1/32 7000-7000;UdpSend 127.0.0.1/32 7001-7001' \
  -- listen 127.0.0.1:7000
# terminal 2
hirsel run examples/peer --grant Clock --grant Random --grant Stdin --grant Stdout \
  --grant Stderr --grant 'Net=UdpBind 127.0.0.1/32 7001-7001;UdpSend 127.0.0.1/32 7000-7000' \
  -- connect 127.0.0.1:7001 127.0.0.1:7000
```

Paste each side's first stdout line into the other side's stdin. A peer id equal to this
endpoint's own id is refused before anything is dialed.

## Bounds

- The listener echoes at most 64 KiB and refuses a longer stream instead of echoing part of
  it. It waits 300 s for the peer to connect.
- The dialer reads at most 1000 bytes of reply, as upstream's `read_to_end(1000)` does.
- The handshake and echo get 30 s. Stdin gets 300 s to supply the id.
- After the exchange the endpoint keeps answering for 1 s so its close reaches the peer.

## Checks

- The listener grants inbound admission to that one id only, and also requires that
  the admitted connection's key and ALPN match.
- The listener treats the peer's first bidirectional stream as the request and waits for the
  stream's FIN. It succeeds only when the peer closes with code 0 after the whole echo and its
  FIN were queued. It reports whether the peer's acknowledgement of that FIN was seen. That
  acknowledgement can arrive in the same packet as the close, so it is not required.
- The dialer requires the connected key to be the expected id and the reply up to FIN to be
  exactly the request.
- The request must arrive on a bidirectional stream the dialer opened. A unidirectional
  request stream, or any stream the listener opens toward the dialer, is refused.
- A socket error that waiting cannot clear, such as a send the Net grant forbids, ends the
  run at once. A transient one (ICMP refusal or unreachability, a reset, a full buffer) is
  reported once and waited out a tick at a time until the deadline.
- Early data, a reset or stopped stream, a wrong ALPN or key, and a close before the echo
  completes all end the run with exit status 1.
