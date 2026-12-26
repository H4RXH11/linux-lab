obj-m += hello.o

# Must be the same tree (and config) as the kernel you boot.
KDIR ?= $(abspath $(CURDIR)/../../build/linux)

all:
	$(MAKE) -C $(KDIR) M=$(CURDIR) LOCALVERSION= modules

clean:
	$(MAKE) -C $(KDIR) M=$(CURDIR) clean
