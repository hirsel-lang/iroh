#!/usr/bin/env bash
# The negative case requires a real compiler refusal in a physically isolated workspace.
set -euo pipefail
role=${1:?direct, negative, transit or client}
case "$role" in
    direct|negative) fixture=direct ;;
    transit|client) fixture=$role ;;
    *) exit 2 ;;
esac
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
cd -- "$root"
export HIRSEL_MAX_JOBS=2
tmp=$(mktemp -d "${SCRATCH:?}/$role.XXXXXXXX")
echo "$tmp"
mkdir -p build
tool=$(mktemp -d build/isolate.XXXXXXXX)
"${RUNNER:?}" "${HIRSEL:?}" build tests/relay_isolation/stage --frozen --package-store vendor \
    --grant LaunchReadOnlyDir=source --grant LaunchDir=dest -o "$tool/prepare"
mv "$tool/prepare" "$tmp/prepare"
rmdir "$tool"
cd -- "$tmp"
prepare=("$RUNNER" ./prepare --hirsel-dir=source "$root" --hirsel-dir=dest "$PWD" --)
"${prepare[@]}" stage "$role"
store=${PACKAGE_STORE:-$root/vendor}
"$RUNNER" "$HIRSEL" lock . --offline --package-store "$store"
set -- build "tests/relay_isolation/$fixture" --frozen --package-store "$store" -o program
if [ "$fixture" = transit ]; then set -- "$@" --dir quota; fi
if [ "$role" = negative ]; then
    if "$RUNNER" "$HIRSEL" "$@" >refusal 2>&1; then
        echo 'relay linked in direct build' >&2
        exit 1
    fi
    cat refusal
    test ! -f program
    "${prepare[@]}" check "$role"
else
    "$RUNNER" "$HIRSEL" "$@"
    "${prepare[@]}" check "$role"
    "$RUNNER" ./program
fi
