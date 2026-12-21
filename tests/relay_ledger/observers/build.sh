#!/usr/bin/env bash
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
revision=${HL_REV:-a9439be6c7c3f53a42e362333e1fdac32ec9bfa2}
mkdir -p owners/quota
cd -- owners || exit 1
git -C "${HL_GIT:?}" archive "$revision" core/programs/{compute,compute_lab,completion_cost,claim_rule,fleet_kernel,fleet/placement_pool.hirsel,fleet/live_control.hirsel} | tar -x --strip-components=2
"$RUNNER" ../stage-observers --hirsel-dir=owners "$PWD" --hirsel-dir=fixture "$here" --
sha256sum observers/slots.hirsel
"$RUNNER" "$HIRSEL" lock . --offline --package-store "$PKG_STORE"
"$RUNNER" "$HIRSEL" build observers --frozen --package-store "$PKG_STORE" --dir quota --grant Stdin --grant Stdout -o pool-observers
mv pool-observers ../pool-observers
