#!/usr/bin/env bash
# Boot unattended, save the logs into docs/, and check that everything worked.
#   scripts/test_boot.sh [labtest|labbench]
. "$(dirname "$0")/common.sh"
require_linux
mode="${1:-labtest}"
log="$ROOT/docs/boot.log"

EXTRA_APPEND="$mode" timeout "${BOOT_TIMEOUT:-900}" "$ROOT/scripts/run.sh" </dev/null 2>&1 \
    | tr -d '\r' > "$log" || die "QEMU failed or timed out; see $log"

sed -n '/^--- dmesg begin$/,/^--- dmesg end$/p' "$log" | sed '1d;$d' > "$ROOT/docs/dmesg.txt"

fail=0
check() { if grep -qE -- "$1" "$log"; then echo "PASS  $2"; else echo "FAIL  $2"; fail=1; fi; }
check '^Booted lab kernel' "booted to /init"
check '^number=42 uptime=' "/proc/lab shows module data"
check '^lab_hello\(21\) = 42' "system call returns 42"
check 'lab_hello: invalid argument rejected' "system call rejects bad input"
check 'hello: unloaded' "module unloads"
check '^LAB DONE' "clean shutdown"

if [ "$mode" = labbench ]; then
    out="$ROOT/syscall/results/latency.csv"
    { echo "batch,lab_hello_ns,getppid_ns"; sed -n 's/^CSV,//p' "$log"; } > "$out"
    accel=$(sed -n 's/^accel=//p' "$log" | head -1)
    echo "accel=$accel (tcg means emulated: compare only the ratio to getppid)" > "$ROOT/syscall/results/env.txt"
    # Keep the saved boot log readable.
    sed -i '/^CSV,/d' "$log"
    echo "wrote $out"
fi
exit $fail
