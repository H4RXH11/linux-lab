#!/usr/bin/env bash
# Build (or with "clean", clean) the out-of-tree module against build/linux.
. "$(dirname "$0")/common.sh"
require_linux
[ -f "$KDIR/Module.symvers" ] || die "build the kernel first (make kernel)"
make -C "$ROOT/modules/hello" KDIR="$KDIR" "${1:-all}"
