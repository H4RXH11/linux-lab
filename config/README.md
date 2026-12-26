# Kernel configuration

`lab.config` is merged on top of `make defconfig`. The build writes the resulting
difference against plain defconfig to `docs/config-diff.txt`.

`make kernel FAST=1` starts from `tinyconfig` plus `fast.config` instead. It builds
far less code and is meant for quick iteration on slow machines. Use the default
build for the results you publish.

By default the build also runs `make mod2noconfig`, which turns off the driver
modules that `defconfig` enables. Module support itself stays on, and the boot
drivers for QEMU's `virt` machine are built in. Use
`RECONFIGURE=1 ALL_MODULES=1 make kernel` for the unmodified module set.
