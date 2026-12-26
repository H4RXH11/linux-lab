#!/usr/bin/env bash
# Download the pinned kernel and BusyBox, verify them, unpack, and apply our patch.
. "$(dirname "$0")/common.sh"
require_linux

KBASE="https://cdn.kernel.org/pub/linux/kernel/v${KERNEL_VERSION%%.*}.x"
KERNEL_URL="${KERNEL_URL:-$KBASE/linux-$KERNEL_VERSION.tar.xz}"
BUSYBOX_URL="${BUSYBOX_URL:-https://busybox.net/downloads/busybox-$BUSYBOX_VERSION.tar.bz2}"
DL="$BUILD/downloads"
mkdir -p "$DL"

download() { # url dest
    [ -f "$2" ] && return
    echo "downloading $1"
    wget -nv -O "$2.part" "$1" 2>/dev/null || curl -fL -o "$2.part" "$1" || die "download failed: $1"
    mv "$2.part" "$2"
}

verify() { # file checksum-list-url name-in-list
    if [ "${SKIP_VERIFY:-0}" = 1 ]; then echo "WARNING: checksum not verified for $1"; return; fi
    download "$2" "$DL/$3.checksums"
    local want have
    want=$(awk -v f="$3" '$2 == f {print $1}' "$DL/$3.checksums")
    have=$(sha256sum "$1" | awk '{print $1}')
    [ -n "$want" ] && [ "$want" = "$have" ] || die "checksum mismatch for $1 (delete build/downloads and retry)"
    echo "checksum ok: $3"
}

unpack() { # tarball dest
    rm -rf "$2"; mkdir -p "$2"
    tar -xf "$1" -C "$2" --strip-components=1
}

if [ ! -f "$KDIR/.lab_ready" ]; then
    kfile="$DL/$(basename "$KERNEL_URL")"
    download "$KERNEL_URL" "$kfile"
    verify "$kfile" "$KBASE/sha256sums.asc" "linux-$KERNEL_VERSION.tar.xz"
    echo "unpacking the kernel and recording a pristine git baseline (a few minutes)"
    unpack "$kfile" "$KDIR"
    git -C "$KDIR" init -q
    git -C "$KDIR" add -Af
    git -C "$KDIR" -c user.name=lab -c user.email=lab@localhost commit -qm base
    echo "applying syscall/lab_hello.patch"
    patch -d "$KDIR" -p1 --fuzz=0 < "$ROOT/syscall/lab_hello.patch"
    touch "$KDIR/.lab_ready"
else
    echo "kernel already prepared in $KDIR"
fi

if [ ! -f "$BBDIR/.lab_ready" ]; then
    bfile="$DL/$(basename "$BUSYBOX_URL")"
    download "$BUSYBOX_URL" "$bfile"
    verify "$bfile" "$BUSYBOX_URL.sha256" "busybox-$BUSYBOX_VERSION.tar.bz2"
    unpack "$bfile" "$BBDIR"
    touch "$BBDIR/.lab_ready"
else
    echo "BusyBox already prepared in $BBDIR"
fi
