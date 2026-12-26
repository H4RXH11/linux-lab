/*
 * Call lab_hello from user space.
 *   test_syscall          functional test
 *   test_syscall --bench  time lab_hello against getppid, print CSV lines
 */
#define _GNU_SOURCE
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

#ifndef LAB_HELLO_NR
#define LAB_HELLO_NR 470
#endif

#define BATCHES 10000
#define CALLS 100

static double now_ns(void)
{
	struct timespec t;

	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec * 1e9 + t.tv_nsec;
}

static double time_batch(long nr)
{
	double start = now_ns();

	for (int i = 0; i < CALLS; i++)
		syscall(nr, 21);	/* getppid ignores the argument */
	return (now_ns() - start) / CALLS;
}

static int bench(void)
{
	static double hello[BATCHES], ppid[BATCHES];

	/* Alternate which goes first so drift affects both equally. */
	for (int b = 0; b < BATCHES; b++) {
		if (b & 1) {
			hello[b] = time_batch(LAB_HELLO_NR);
			ppid[b] = time_batch(SYS_getppid);
		} else {
			ppid[b] = time_batch(SYS_getppid);
			hello[b] = time_batch(LAB_HELLO_NR);
		}
	}
	/* Print afterwards so console output does not disturb the timing. */
	for (int b = 0; b < BATCHES; b++)
		printf("CSV,%d,%.1f,%.1f\n", b, hello[b], ppid[b]);
	return 0;
}

int main(int argc, char **argv)
{
	long r = syscall(LAB_HELLO_NR, 21);

	if (r < 0) {
		printf("lab_hello failed: %s (is this the lab kernel?)\n", strerror(errno));
		return 1;
	}
	if (argc > 1 && !strcmp(argv[1], "--bench"))
		return bench();

	printf("lab_hello(21) = %ld\n", r);
	errno = 0;
	if (syscall(LAB_HELLO_NR, INT_MAX) == -1 && errno == EINVAL)
		printf("lab_hello: invalid argument rejected\n");
	else
		return 1;
	return r == 42 ? 0 : 1;
}
