#!/usr/bin/env bash
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
export HIRSEL_JOBS=2
work=$(mktemp -d "${SCRATCH:?}/udp-relay.XXXXXXXX")
echo "$work"
cd -- "$work" || exit 1
"$here/../observers/build.sh"
"$here/build.sh"
"$RUNNER" python3 -B "$here/join.py"
"$RUNNER" "$HIRSEL" test tests/relay_ledger/udp --offline --package-store "$PKG_STORE" \
    -j2 --test-timeout 300 --rerun --exact local/relay_udp@1/main/paced_socket_under_pressure \
    --test-outputs "$work/pressure"
