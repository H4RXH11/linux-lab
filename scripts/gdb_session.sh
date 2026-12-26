#!/usr/bin/env bash
# Boot with the gdb stub and record a scripted session into docs/gdb-session.txt.
. "$(dirname "$0")/common.sh"
require_linux

GDB_BIN="${GDB_BIN:-$(command -v gdb-multiarch || command -v gdb)}"
[ -n "$GDB_BIN" ] || die "gdb not found"
[ -e "$KDIR/vmlinux-gdb.py" ] || die "gdb scripts missing (make kernel)"

GDB=1 EXTRA_APPEND=labtest "$ROOT/scripts/run.sh" </dev/null >"$BUILD/gdb-qemu.log" 2>&1 &
qemu=$!
trap 'kill $qemu 2>/dev/null || true' EXIT
sleep 3

cd "$ROOT"
timeout 600 "$GDB_BIN" -q -batch -iex "add-auto-load-safe-path $KDIR" \
    -iex "directory $KDIR" -x "$ROOT/scripts/gdb_session.gdb" "$KDIR/vmlinux" \
    </dev/null 2>&1 | tee "$ROOT/docs/gdb-session.txt"
