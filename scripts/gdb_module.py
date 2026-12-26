# Load modules/hello/hello.ko symbols, including .init.text.
# The kernel's lx-symbols helper skips .init.text in 6.18, so a breakpoint in an
# __init function cannot be placed with it. Run this while stopped in
# do_init_module(mod).
import gdb

grp = gdb.parse_and_eval("mod")["sect_attrs"].dereference()["grp"]
addr = {}
i = 0
while int(grp["bin_attrs"][i]) != 0:
    attr = grp["bin_attrs"][i].dereference()
    addr[attr["attr"]["name"].string()] = int(attr["private"])
    i += 1

wanted = [".init.text", ".exit.text", ".data", ".rodata", ".bss"]
opts = " ".join("-s %s %#x" % (s, addr[s]) for s in wanted if s in addr)
gdb.execute("add-symbol-file modules/hello/hello.ko %#x %s" % (addr[".text"], opts))
