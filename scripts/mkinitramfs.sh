#!/usr/bin/env bash
# Pack BusyBox, /init, our module and the test program into a cpio.gz.
# Uses the kernel's gen_init_cpio, so no root is needed to create /dev/console.
. "$(dirname "$0")/common.sh"
require_linux

[ -x "$BBDIR/_install/bin/busybox" ] || die "BusyBox not built"
[ -f "$ROOT/modules/hello/hello.ko" ] || die "module not built (make modules)"

test_bin="$BUILD/test_syscall"
"${CROSS_COMPILE}gcc" -O2 -Wall -Wextra -static -DLAB_HELLO_NR="$LAB_HELLO_NR" \
    -o "$test_bin" "$ROOT/syscall/user/test_syscall.c"
cc -O2 -o "$BUILD/gen_init_cpio" "$KDIR/usr/gen_init_cpio.c"

spec="$BUILD/initramfs.list"
{
    for d in bin sbin etc proc sys dev tmp root usr usr/bin usr/sbin lib lib/modules; do
        echo "dir /$d 0755 0 0"
    done
    echo "nod /dev/console 0600 0 0 c 5 1"
    echo "nod /dev/null 0666 0 0 c 1 3"
    cd "$BBDIR/_install"
    find . -type f | sort | while read -r f; do echo "file /${f#./} $BBDIR/_install/${f#./} 0755 0 0"; done
    find . -type l | sort | while read -r f; do echo "slink /${f#./} $(readlink "$f") 0777 0 0"; done
    echo "file /init $ROOT/initramfs/init 0755 0 0"
    echo "file /lib/modules/hello.ko $ROOT/modules/hello/hello.ko 0644 0 0"
    echo "file /bin/test_syscall $test_bin 0755 0 0"
} > "$spec"

"$BUILD/gen_init_cpio" "$spec" | gzip -9 > "$BUILD/initramfs.cpio.gz"
ls -lh "$BUILD/initramfs.cpio.gz"
