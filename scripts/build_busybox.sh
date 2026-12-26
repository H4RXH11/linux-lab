#!/usr/bin/env bash
# Build a statically linked BusyBox into build/busybox/_install.
. "$(dirname "$0")/common.sh"
require_linux
[ -f "$BBDIR/.lab_ready" ] || die "run 'make fetch' first"
cd "$BBDIR"
[ -x _install/bin/busybox ] && { echo "BusyBox already built"; exit 0; }

make defconfig >/dev/null
sed -i 's/^# CONFIG_STATIC is not set$/CONFIG_STATIC=y/' .config
# tc does not compile against Linux 6.8+ headers.
sed -i 's/^CONFIG_TC=y$/# CONFIG_TC is not set/' .config
set +o pipefail
yes "" | make oldconfig >/dev/null
set -o pipefail
make -j"$JOBS" CROSS_COMPILE="$CROSS_COMPILE"
make CROSS_COMPILE="$CROSS_COMPILE" install >/dev/null
ls -lh _install/bin/busybox
