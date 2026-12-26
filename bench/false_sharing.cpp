// Experiment 3: two threads, two independent counters, same or separate lines.
//   false_sharing <adjacent|padded> <run>    value = ms
#include "common.hpp"
#include <atomic>
#include <cstring>
#include <thread>

// The outer alignment guarantees both counters land in the SAME 128-byte line.
struct alignas(128) Adjacent {
    std::atomic<long> a{0};
    std::atomic<long> b{0};
};
struct Padded {
    alignas(128) std::atomic<long> a{0};
    alignas(128) std::atomic<long> b{0};
};

constexpr long increments = 100'000'000;

template <class Counters>
static double measure() {
    Counters c;
    std::atomic<int> ready{0};
    std::atomic<bool> go{false};

    auto work = [&](std::atomic<long>& counter) {
        prefer_fast_cores();
        ready.fetch_add(1);
        while (!go.load(std::memory_order_acquire)) std::this_thread::yield();
        for (long i = 0; i < increments; ++i) counter.fetch_add(1, std::memory_order_relaxed);
    };

    std::thread first(work, std::ref(c.a)), second(work, std::ref(c.b));
    while (ready.load() != 2) std::this_thread::yield();
    const auto start = Clock::now();
    go.store(true, std::memory_order_release);
    first.join();
    second.join();
    const double ms = ns_since(start) / 1e6;

    if (c.a.load() != increments || c.b.load() != increments) std::abort();
    return ms;
}

int main(int argc, char** argv) {
    if (argc != 3) return std::fprintf(stderr, "usage: %s <adjacent|padded> <run>\n", argv[0]), 2;
    prefer_fast_cores();
    const int run = std::atoi(argv[2]);
    if (std::strcmp(argv[1], "adjacent") == 0) emit("adjacent", 0, run, measure<Adjacent>());
    else if (std::strcmp(argv[1], "padded") == 0) emit("padded", 0, run, measure<Padded>());
    else return 2;
}
