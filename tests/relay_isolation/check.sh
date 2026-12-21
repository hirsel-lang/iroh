#!/usr/bin/env bash
# Build from physically separate closures. Usage: check.sh direct|negative|transit|client
# Set RUNNER to a single-command wrapper, HIRSEL to the CLI, and SCRATCH
# to an absolute build directory. PACKAGE_STORE defaults to the vendored package store.
set -eu
role=${1:?role}
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d "${SCRATCH:?}/$role.XXXXXXXX")
case "$role" in
    direct|negative) fixture=direct; libs="path_driver paths nat_traversal" ;;
    transit|client) fixture=$role; libs="packet_relay relay_wire" ;;
    *) exit 2 ;;
esac
pkg="tests/relay_isolation/$fixture"
mkdir -p "$tmp/libs" "$tmp/$pkg" "$tmp/quota"
cp "$root/$pkg"/{hirsel.hdata,main.hirsel} "$tmp/$pkg/"
if [ "$role" = negative ]; then
    sed -i '/let d = path_driver.discovery/a\    let _ = relay.canonical("https://example.invalid/")' "$tmp/$pkg/main.hirsel"
fi
cd -- "$tmp" || exit 1
{
    printf 'pkg_v1.Workspace(members: ["%s",\n' "$pkg"
    for lib in $libs; do
        cp -R "$root/libs/$lib" libs/
        printf '    "libs/%s",\n' "$lib"
    done
    if [ "$role" = transit ]; then printf '    "libs/packet_relay/service",\n'; fi
    printf '])\n'
} > hirsel.hdata
export HIRSEL_MAX_JOBS=2
set -- --package-store "${PACKAGE_STORE:-$root/vendor}"
"${RUNNER:?}" "${HIRSEL:?}" lock . --offline "$@"
set -- build "$pkg" --frozen "$@" -o program
if [ "$fixture" = transit ]; then set -- "$@" --dir quota; fi
echo "$tmp"
if [ "$role" = negative ]; then
    if "${RUNNER:?}" "${HIRSEL:?}" "$@" >refusal 2>&1; then
        echo 'relay linked in direct build' >&2
        exit 1
    fi
    cat refusal
    grep -Fq "$pkg/main.hirsel:3:19-28: unknown function" refusal
    grep -Fq 'relay.canonical("https://example.invalid/")' refusal
    test ! -f program
    exit
fi
"${RUNNER:?}" "${HIRSEL:?}" "$@"
if [ "$fixture" = direct ] && grep -Eq 'hirsel.ai/(iroh|relay|packet_relay)' hirsel.lock; then
    echo 'forbidden direct dependency' >&2
    exit 1
fi
if [ "$fixture" != direct ] && grep -Ei '(/|")(app|operator|store|fleet)[^"]*@' hirsel.lock; then
    echo 'forbidden transit dependency' >&2
    exit 1
fi
"$RUNNER" "$tmp/program"
