# Relay isolation

Run from the checkout root. Use an absolute compiler path in `HIRSEL`, the approved compiler digest in `HIRSEL_SHA256`, and the host's admission wrapper in `RUNNER`. Set `SCRATCH` to a new empty directory outside any workspace and `HIRSEL_CACHE_DIR` to the shared cache. Use absolute paths throughout. The last argument to the preparation step selects the verified package store.

Keep the scratch directory private. Preparation checks its compiler copy against the approved digest before writing an Exec profile bound to that path, an offline lock command and three literal build commands. Each fixture gets only its permitted dependencies. Only the transit program receives a quota directory.

```sh
set -eu
mkdir -p build
mkdir -m 700 "$SCRATCH/kit"
cp -p "$HIRSEL" "$SCRATCH/kit/hirsel"
cp -R "$(dirname "$HIRSEL")/toolchain" "$(dirname "$HIRSEL")/core-packages" "$SCRATCH/kit/"
"$RUNNER" "$HIRSEL" build tests/relay_isolation/stage --frozen --package-store vendor \
    --grant LaunchReadOnlyDir=source --grant LaunchDir=work --grant LaunchDir=out -o build/prepare
"$RUNNER" build/prepare --hirsel-dir=source "$PWD" --hirsel-dir=work "$SCRATCH" \
    --hirsel-dir=out "$PWD/build" -- "$HIRSEL_SHA256" "$SCRATCH" "$HIRSEL_CACHE_DIR" "$PWD/vendor"
"$RUNNER" "$HIRSEL" test tests/relay_isolation/stage --all --frozen --package-store vendor \
    --grant Fs --grant Tasks --grant 'Exec=build/isolation.hdata hirsel' --fixture scratch="$SCRATCH" \
    --exact local/stage_isolation@1/main/isolated_closures --rerun --test-timeout 300 -j 2
(cd "$SCRATCH/direct" && "$RUNNER" ./program)
(cd "$SCRATCH/transit" && "$RUNNER" ./program)
(cd "$SCRATCH/client" && "$RUNNER" ./program)
```

All three program exits are required. The host admits them separately because they are produced after the compiler grant is bound. The negative workspace must yield the missing relay import diagnostic and no executable.
