#!/usr/bin/env bash
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
root=$(cd -- "$here/../../.." && pwd)
mkdir -p libs tests/relay_ledger quota
cp -R "$root"/libs/{relay_wire,packet_relay,path_driver,multipath,nat_traversal,paths} libs/
cp -R "$root/tests/network_lab" tests/
cp -R "$here" tests/relay_ledger/
cat > hirsel.hcfg <<'CFG'
pkg_v1.Workspace(members: [
    "libs/relay_wire","libs/packet_relay","libs/packet_relay/service",
    "libs/path_driver","libs/multipath","libs/nat_traversal","libs/paths",
    "tests/network_lab","tests/relay_ledger/udp",
])
CFG
"$RUNNER" "$HIRSEL" build tests/relay_ledger/udp --offline --package-store "$PKG_STORE" \
    --dir quota --grant Stdin --grant Stdout --grant Clock \
    --grant 'Net=UdpBind 127.0.0.1/32 0-65535;UdpSend 127.0.0.1/32 0-65535' -o relay-udp
