#!/usr/bin/env bash
set -eu
here=$(cd -- "$(dirname -- "$0")" && pwd)
export HIRSEL_JOBS=2
work=$(mktemp -d "${SCRATCH:?}/relay-loss.XXXXXXXX")
echo "$work"
cd -- "$work" || exit 1
mkdir libs tests quota
cp -R "$here"/../../libs/{relay_wire,packet_relay} libs/
cp -R "$here" tests/
echo 'pkg_v1.Workspace(members: ["libs/relay_wire","libs/packet_relay","libs/packet_relay/service","tests/relay_ledger"])' > hirsel.hcfg
"${RUNNER:?}" "${HIRSEL:?}" build tests/relay_ledger --dir quota --grant Stdin --grant Stdout -o relay-ledger
"$RUNNER" python3 -B tests/relay_ledger/process.py
