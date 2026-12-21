#!/usr/bin/env bash
# HL is the matching Hirsel source tree. RUNNER admits one bounded command.
# Each invocation starts with an empty proof directory and freshly extracts
# the exact package used by the native service, including its private helpers.
set -eu
here=$(cd -- "$(dirname -- "$0")" && pwd)
export HIRSEL_MAX_JOBS=2
work=$(mktemp -d "${SCRATCH:?}/ledger-proof.XXXXXXXX")
echo "$work"
cd -- "$work" || exit 1
cp "${HL:?}"/tools/lean/{Hirsel.lean,Store.lean,lean-toolchain} .
cp "$HL/proofs/fleet/FleetCapacity.lean" "$here/Conservation.lean" .
printf '#!/bin/bash\nexec %q %q "$@"\n' "${RUNNER:?}" "${HIRSEL:?}" > compiler
chmod +x compiler
PYTHONPATH="$HL/core/tools" python3 -B - "$HL" "$here/../../libs/packet_relay/service" <<'PY'
import json
from pathlib import Path
import sys
import store_tests

root, package = map(Path, sys.argv[1:])
manifest = store_tests.inputs(root, package=package.resolve(), compiler=Path("compiler").resolve())
Path("inputs.json").write_text(json.dumps(manifest))
PY
module=hirsel.ai/packet_relay_service@1/packet_relay_service
store=${STORE:-"$HOME/.cache/hirsel/store"}
./compiler lean probe --inputs inputs.json --store "$store" -- "$module/debit" "$module/settle" > probe
cat probe
printf '%s/debit: 0 refusals\n%s/settle: 0 refusals\n' "$module" "$module" | diff -u - probe
./compiler lean extract "$module" --inputs inputs.json --store "$store" -o Ledger.lean -- held moved debit settle
export LEAN_PATH="$work"
for file in Hirsel Store FleetCapacity Ledger Conservation; do
    "$RUNNER" lean -j2 -DwarningAsError=true -o "$file.olean" "$file.lean"
done
sha256sum Ledger.lean Conservation.lean FleetCapacity.lean
