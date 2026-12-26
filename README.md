# linux-lab

A custom arm64 Linux kernel (a module, a `/proc` file and a new system call) plus a
measured study of CPU and cache behaviour on an Apple M4.

| Part | What | Where it runs |
|---|---|---|
| A. Boot | Linux 6.18 LTS + static BusyBox initramfs in QEMU | Ubuntu arm64 VM (UTM) |
| B. Modify | `hello` module, `/proc/lab`, `lab_hello` system call, gdb | same VM |
| C. Measure | four benchmarks, 30 runs each, statistical tests | macOS |

## Reproduce

### Kernel (Ubuntu 24.04 arm64)

```sh
sudo apt install build-essential flex bison libssl-dev libelf-dev bc libncurses-dev \
    dwarves cpio qemu-system-arm gdb wget git python3
git clone <this repo> ~/linux-lab && cd ~/linux-lab   # not a macOS shared folder
make fetch kernel initramfs run       # shell inside QEMU; exit with Ctrl-A then X
make test                             # unattended boot with pass/fail checks
make gdb-session                      # scripted debugging transcript
make syscall-bench                    # optional system call timing
```

Source versions are pinned in `versions.env`. `make kernel FAST=1` builds a tiny
configuration for quick iteration.

### Benchmarks (macOS)

```sh
xcode-select --install
make sysctl venv
make bench      # plug in, Low Power Mode off, close other apps; expect a long run
make analyze    # writes analysis/results.md and docs/plots/
```

## Boot sequence

1. QEMU loads the kernel `Image` and the initramfs into the virtual machine's memory.
2. The kernel initialises memory, interrupts, timers, CPUs and drivers.
3. It unpacks the initramfs into a RAM filesystem and runs `/init` as process 1.
4. `/init` mounts `/proc`, `/sys` and `/dev`, loads `hello.ko` and calls `lab_hello`.
5. It starts a BusyBox shell on the serial console `ttyAMA0`.

The configuration changes against `defconfig` are in `config/lab.config`, and the
resulting diff is in `docs/config-diff.txt`.

## The module and `/proc/lab`

`modules/hello/hello.c` takes an integer parameter `number`, logs it on load, and
creates `/proc/lab`. The contents are generated on every read:

```sh
insmod /lib/modules/hello.ko number=42
cat /proc/lab        # number=42 uptime=...s jiffies=...
rmmod hello
```

## The system call

`long lab_hello(int x)` is number 470. It returns `2 * x`, or `-EINVAL` if `x` is
negative or the result would not fit in an `int`. The whole change is in
`syscall/lab_hello.patch`, and `make fetch` applies it to a clean tree.

Since Linux 6.11, arm64 generates its system call table from `scripts/syscall.tbl`.
Many older guides edit `include/uapi/asm-generic/unistd.h`, which this arm64 build
no longer reads for its table.

## Debugging

`make gdb-session` stops at `start_kernel`, in the module's init function, in the
`/proc/lab` read function and inside `lab_hello`. In 6.18 the kernel's `lx-symbols`
helper does not load a module's `.init.text` section, so `scripts/gdb_module.py`
loads the module with it in order to break in `hello_init`.

For an interactive session, run `make debug` in one terminal and
`gdb build/linux/vmlinux` in another, then `target remote :1234`.

## Measurement method

* One measurement per process. Each program does its own warm-up where it matters.
* 31 rounds; round 0 is discarded. Configurations are shuffled within each round, so
  slow thermal drift is spread across all of them.
* `steady_clock` wall time. No hardware counters are used.
* Mean with 95% t-interval, Welch t-tests, Levene, ANOVA with Tukey HSD, a
  Kruskal-Wallis cross-check and linear regression (`analysis/analyze.py`).

Design choices that affect the results:

* **Pointer chase:** one node per 128-byte line, linked as a single random cycle.
* **Branch:** 128 different 32K blocks, so the predictor cannot simply memorise one
  random sequence. The body is a non-inlined call, so it stays a real branch.
* **False sharing:** the adjacent counters are aligned so that they share one line.
* **Loop order:** the compiler may vectorise `ikj` but not the floating-point sum in
  `ijk`. The comparison therefore includes that effect as well as locality.

## Hypotheses

Written before measuring. Edit them to say what **you** expect.

1. Latency rises in steps near the P-core L1d and L2 sizes.
2. Stride cost per element rises up to 32 ints (128 bytes), then changes much less.
3. Sorted data is several times faster than random data.
4. Padded counters are faster than adjacent ones.
5. At N = 512 the order from fastest to slowest is ikj, ijk, jki.
6. `ijk` time grows as N³ while the data stays in the same cache level.

## Results

Measured on an Apple M4, macOS 27.3, on charger power, 30 runs per configuration.
Values are means with 95% CI. Full tables: [analysis/results.md](analysis/results.md).

### Working-set size
![Latency against working-set size](docs/plots/cache_sweep.png)

Latency was 0.68 ns up to about 100 KB, about 4.8 ns from 236 KB to 2.7 MB, and
about 90 ns for large arrays. The first step matches the 128 KB L1 cache. The rise
towards main memory is gradual around the 16 MB L2 size, so that step is less sharp.

### Stride
![Cost against stride](docs/plots/stride.png)

Cost rose from 0.28 ns (stride 1) to 3.1 ns (stride 32, one 128-byte line). I expected
it to level off there, but it reached 7.1 ns at stride 256, so the prediction only
partly held. Prefetching or TLB misses may explain it; I did not test this.

### Branch prediction
![Random and sorted data](docs/plots/branch.png)

Random data took 181 ± 0.3 ms and sorted data 31.7 ± 0.1 ms, a 5.7x difference
(Welch t-test, p < 0.001). This fits branch prediction: sorted data makes the
`if` easy to guess.

### False sharing
![Adjacent and padded counters](docs/plots/false_sharing.png)

Adjacent counters took 595 ± 8 ms and padded counters 159 ± 0.3 ms, a 3.7x
difference (Welch t-test, p < 0.001). Adjacent counters share a cache line, so the
two cores keep taking it from each other.

### Loop order
![Matrix multiplication by loop order](docs/plots/matmul_orders.png)

At N = 512, `ikj` took 16.5 ms, `ijk` 106 ms and `jki` 643 ms (ANOVA, p < 0.001).
`ikj` walks memory in order, while `jki` jumps a whole row at every step.

A line fitted to `ijk` time against N³ has R² = 0.999, but the cost per multiply-add
still rose from 0.50 to about 0.75 ns, so time grows slightly faster than N³.

## Limitations

* One Apple silicon laptop, with changing clock frequency and temperature.
* macOS offers no thread pinning; the benchmarks only request a high QoS class.
* No hardware performance counters were used, so causes are inferred from timing.
  The experiments should be repeated on native Linux with `perf` if possible.
* The kernel runs in a virtual machine. Without KVM, QEMU emulates the CPU, so
  system call timings are only meaningful relative to `getppid`.
* `lab_hello` logs only its first call, to keep logging out of the timing.
* Syscall percentiles are over averages of 100-call batches, not single calls.

## Common problems

| Symptom | Fix |
|---|---|
| `uname -m` prints `x86_64` in the VM | The VM is emulated; recreate it as ARM64 |
| Kernel build is killed or the disk fills | `JOBS=4 make kernel`; keep about 20 GB free |
| QEMU is very slow | Check `ls -l /dev/kvm`; without access QEMU emulates |
| `Invalid module format` | Run `make modules initramfs` against the kernel you boot |
| Changed `config/lab.config` has no effect | `RECONFIGURE=1 make kernel` |
| Benchmarks vary a lot | Plug in, close browsers, try `RUNS=50 make bench` |
