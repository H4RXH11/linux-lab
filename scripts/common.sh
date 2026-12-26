# Sourced by the other scripts.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="$ROOT/build"
KDIR="$BUILD/linux"
BBDIR="$BUILD/busybox"
# shellcheck disable=SC1091
. "$ROOT/versions.env"

die() { echo "error: $*" >&2; exit 1; }

require_linux() {
    [ "$(uname -s)" = Linux ] || die "run this inside the Ubuntu VM, not on macOS"
    case "$ROOT" in *[[:space:]]*) die "the kernel build cannot handle spaces in the path: $ROOT" ;; esac
}

export ARCH=arm64
# Native build on an arm64 VM; cross compiler anywhere else.
if [ -z "${CROSS_COMPILE+x}" ]; then
    if [ "$(uname -m)" = aarch64 ]; then CROSS_COMPILE=""; else CROSS_COMPILE=aarch64-linux-gnu-; fi
fi
export CROSS_COMPILE
JOBS="${JOBS:-$(nproc 2>/dev/null || echo 2)}"
