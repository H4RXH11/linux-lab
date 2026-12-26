// SPDX-License-Identifier: GPL-2.0
/* A small module: takes one parameter and publishes live data in /proc/lab. */
#define pr_fmt(fmt) KBUILD_MODNAME ": " fmt

#include <linux/init.h>
#include <linux/jiffies.h>
#include <linux/module.h>
#include <linux/moduleparam.h>
#include <linux/proc_fs.h>
#include <linux/seq_file.h>
#include <linux/timekeeping.h>

static int number = 7;
module_param(number, int, 0444);
MODULE_PARM_DESC(number, "integer echoed in the log and in /proc/lab");

/* Called on every read of /proc/lab, so the values are always current. */
static int lab_show(struct seq_file *m, void *v)
{
	struct timespec64 up;

	ktime_get_boottime_ts64(&up);
	seq_printf(m, "number=%d uptime=%lld.%02lds jiffies=%lu\n",
		   number, (long long)up.tv_sec, up.tv_nsec / 10000000, jiffies);
	return 0;
}

static int __init hello_init(void)
{
	if (!proc_create_single("lab", 0444, NULL, lab_show))
		return -ENOMEM;
	pr_info("loaded, number=%d\n", number);
	return 0;
}

static void __exit hello_exit(void)
{
	remove_proc_entry("lab", NULL);
	pr_info("unloaded\n");
}

module_init(hello_init);
module_exit(hello_exit);

MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("linux-lab demo module with /proc/lab");
