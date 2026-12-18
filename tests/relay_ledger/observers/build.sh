#!/usr/bin/env bash
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
revision=${HL_REV:-a9439be6c7c3f53a42e362333e1fdac32ec9bfa2}
mkdir owners
cd -- owners || exit 1
git -C "${HL_GIT:?}" archive "$revision" core/programs/{compute,compute_lab,completion_cost,claim_rule,fleet_kernel} | tar -x --strip-components=2
cp -R "$here" observers
mv observers/hirsel.hcfg.in observers/hirsel.hcfg
python3 -B observers/stage.py "$HL_GIT" "$revision"
echo 'pkg_v1.Workspace(members: ["compute","compute_lab","completion_cost","claim_rule","fleet_kernel","observers"])' > hirsel.hcfg
sha256sum observers/slots.hirsel
"$RUNNER" "$HIRSEL" build observers --offline --package-store "$PKG_STORE" --dir quota --grant Stdin --grant Stdout -o ../pool-observers
