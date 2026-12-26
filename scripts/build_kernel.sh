#!/usr/bin/env bash
# Configure (first time, or RECONFIGURE=1) and build Image + modules.
. "$(dirname "$0")/common.sh"
require_linux
[ -f "$KDIR/.lab_ready" ] || die "run 'make fetch' first"
cd "$KDIR"

base=defconfig
fragments=("$ROOT/config/lab.config")
if [ "${FAST:-0}" = 1 ]; then base=tinyconfig; fragments+=("$ROOT/config/fast.config"); fi

if [ ! -f .config ] || [ "${RECONFIGURE:-0}" = 1 ] || [ "$(cat .lab_base 2>/dev/null)" != "$base" ]; then
    make "$base"
    cp .config .config.base
    ./scripts/kconfig/merge_config.sh -m .config "${fragments[@]}" >/dev/null
    # defconfig builds over a thousand driver modules that this lab never loads.
    # Drop them (module support stays on). ALL_MODULES=1 keeps them.
    if [ "${ALL_MODULES:-0}" != 1 ]; then make mod2noconfig; fi
    make olddefconfig
    echo "$base" > .lab_base
    # Kconfig silently drops options whose dependencies are unmet, so check.
    for f in "${fragments[@]}"; do
        grep -E '^CONFIG_[A-Z0-9_]+=' "$f" | while read -r line; do
            grep -qxF "$line" .config || echo "WARNING: requested but not set: $line"
        done
    done
    { echo "# diff of the final .config against plain $base"; ./scripts/diffconfig .config.base .config; } \
        > "$ROOT/docs/config-diff.txt"
fi

# LOCALVERSION= stops the build appending "+" because of our local git baseline.
make -j"$JOBS" LOCALVERSION= Image modules
make -j"$JOBS" LOCALVERSION= scripts_gdb
ls -lh arch/arm64/boot/Image
