# linux-lab. Kernel targets run in the Linux VM, bench/analyze targets on macOS.
PYTHON ?= python3
VENV   := .venv
PY     := $(VENV)/bin/python
CAFFEINATE := $(shell command -v caffeinate >/dev/null 2>&1 && echo caffeinate -i)

.PHONY: help fetch kernel busybox modules initramfs run debug test gdb-session \
        syscall-bench sysctl venv bench analyze clean distclean

help:
	@echo "Linux VM:  make fetch kernel initramfs run"
	@echo "           make test | gdb-session | syscall-bench | debug"
	@echo "macOS:     make sysctl venv bench analyze"

fetch:
	./scripts/fetch.sh

kernel:
	./scripts/build_kernel.sh

busybox:
	./scripts/build_busybox.sh

modules:
	./scripts/build_modules.sh

initramfs: busybox modules
	./scripts/mkinitramfs.sh

run:
	./scripts/run.sh

debug:
	GDB=1 ./scripts/run.sh

test: initramfs
	./scripts/test_boot.sh labtest

gdb-session: initramfs
	./scripts/gdb_session.sh

syscall-bench: initramfs
	./scripts/test_boot.sh labbench

sysctl:
	sysctl -a | grep -i cache > docs/sysctl-cache.txt
	@grep -E 'cachelinesize|perflevel0\.(l1d|l2)cachesize' docs/sysctl-cache.txt

venv:
	$(PYTHON) -m venv $(VENV)
	$(PY) -m pip install -q -r analysis/requirements.txt
	$(PY) -m pip freeze > analysis/requirements.lock

bench:
	$(CAFFEINATE) ./bench/run_bench.sh

analyze:
	$(PY) analysis/analyze.py

clean:
	rm -rf bench/bin build/initramfs.cpio.gz build/initramfs.list
	-./scripts/build_modules.sh clean

distclean:
	rm -rf build bench/bin
