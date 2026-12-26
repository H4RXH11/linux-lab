set pagination off
set confirm off
set breakpoint pending on
target remote :1234

echo \n=== stop at start_kernel ===\n
hbreak start_kernel
continue
backtrace
delete

echo \n=== stop when insmod runs, load module symbols ===\n
# The module has no address until it is loaded, so stop just before its init
# function is called and load the symbols there (see gdb_module.py).
hbreak do_init_module
continue
delete
source scripts/gdb_module.py

echo \n=== break in the module init function ===\n
break hello_init
continue
backtrace 3
print number
delete

echo \n=== break in the /proc/lab read function (cat /proc/lab) ===\n
break lab_show
continue
backtrace 4
delete

echo \n=== break inside our system call ===\n
break __arm64_sys_lab_hello
continue
backtrace 3
print/d ((struct pt_regs *)$x0)->regs[0]
delete

detach
quit
