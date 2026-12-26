// Shared by all benchmarks. Each program performs ONE measurement per process and
// prints one CSV line: config,n,run,value
#pragma once
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#ifdef __APPLE__
#include <pthread/qos.h>
#endif

// macOS has no thread pinning; this QoS class biases threads to the P-cores.
inline void prefer_fast_cores() {
#ifdef __APPLE__
    pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE, 0);
#endif
}

using Clock = std::chrono::steady_clock;

inline double ns_since(Clock::time_point start) {
    return std::chrono::duration<double, std::nano>(Clock::now() - start).count();
}

// Makes a result observable so the compiler cannot delete the work behind it.
template <class T>
inline void keep(const T& value) {
    asm volatile("" : : "r,m"(value) : "memory");
}

inline void emit(const char* config, long long n, int run, double value) {
    std::printf("%s,%lld,%d,%.6f\n", config, n, run, value);
}
