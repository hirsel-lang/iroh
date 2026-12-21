# Relay ledger checks

Run from the root of the checkout in a fresh directory under `build`. Use an absolute path for `HIRSEL` and set `RUNNER` to the host's command wrapper. The pipe and UDP peers stop their own writer process at a known protocol barrier. Run these checks only on a host admitted for process loss tests.

```sh
set -eu
mkdir -p build
work=$(mktemp -d build/relay.XXXXXXXX)
here="$PWD/tests/relay_ledger"
"$RUNNER" "$HIRSEL" build tests/relay_ledger --frozen --package-store vendor \
    --dir quota --grant Stdin --grant Stdout -o "$work/relay-ledger"
(cd "$work" && "$RUNNER" python3 -B "$here/process.py")
```

For UDP, set `HL_GIT` to a matching source checkout containing the pinned controller revision, and `PKG_STORE` to its absolute verified package store. Start in the repository root as above.

```sh
set -eu
mkdir -p build
work=$(mktemp -d build/udp.XXXXXXXX)
here="$PWD/tests/relay_ledger"
"$RUNNER" "$HIRSEL" build tests/relay_ledger/stage --frozen --package-store vendor \
    --grant LaunchDir=owners --grant LaunchReadOnlyDir=fixture -o "$work/stage-observers"
"$RUNNER" "$HIRSEL" build tests/relay_ledger/udp --frozen --package-store vendor \
    --dir quota --grant Stdin --grant Stdout --grant Clock \
    --grant 'Net=UdpBind 127.0.0.1/32 0-65535;UdpSend 127.0.0.1/32 0-65535' -o "$work/relay-udp"
(cd "$work" && "$here/observers/build.sh" && "$RUNNER" python3 -B "$here/udp/join.py")
"$RUNNER" "$HIRSEL" test tests/relay_ledger/udp --all --frozen --package-store vendor \
    --grant Fs --grant Clock --grant Random --grant Stdout --grant Net \
    -j 2 --test-timeout 300 --rerun --exact local/relay_udp@1/main/paced_socket_under_pressure \
    --test-outputs "$work/pressure"
```
