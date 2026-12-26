#!/usr/bin/env bash
# Boot the lab kernel. Environment:
#   GDB=1         wait for gdb on :1234
#   ACCEL=tcg|kvm override acceleration
#   EXTRA_APPEND  extra kernel command-line words
. "$(dirname "$0")/common.sh"
require_linux

image="$KDIR/arch/arm64/boot/Image"
initrd="$BUILD/initramfs.cpio.gz"
[ -f "$image" ] || die "no kernel Image (make kernel)"
[ -f "$initrd" ] || die "no initramfs (make initramfs)"

accel="${ACCEL:-}"
if [ -z "$accel" ]; then
    if [ "$(uname -m)" = aarch64 ] && [ -r /dev/kvm ] && [ -w /dev/kvm ]; then accel=kvm; else accel=tcg; fi
fi
if [ "$accel" = kvm ]; then
    machine=(-M virt,gic-version=max -accel kvm -cpu host)
else
    machine=(-M virt -cpu max)
fi

args=("${machine[@]}" -m 1G -smp 2 -nographic -no-reboot
      -kernel "$image" -initrd "$initrd"
      -append "console=ttyAMA0 nokaslr panic=-1 ${EXTRA_APPEND:-}")
[ "${GDB:-0}" = 1 ] && args+=(-s -S)

echo "accel=$accel" >&2
exec qemu-system-aarch64 "${args[@]}"
