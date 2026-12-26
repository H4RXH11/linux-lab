// Experiment 1a: load latency against working-set size (pointer chasing).
//   cache_sweep <bytes> <run>    value = ns per access
#include "common.hpp"
#include <numeric>
#include <random>
#include <utility>
#include <vector>

// One node per 128-byte line (Apple silicon), so every step touches a new line.
struct alignas(128) Node {
    Node* next;
};

int main(int argc, char** argv) {
    if (argc != 3) return std::fprintf(stderr, "usage: %s <bytes> <run>\n", argv[0]), 2;
    prefer_fast_cores();
    const size_t bytes = std::strtoull(argv[1], nullptr, 10);
    const int run = std::atoi(argv[2]);
    const size_t count = bytes / sizeof(Node);
    if (count < 2) return std::fprintf(stderr, "working set too small\n"), 2;

    std::vector<Node> nodes(count);
    std::vector<size_t> order(count);
    std::iota(order.begin(), order.end(), size_t{0});
    // Sattolo's algorithm: a random permutation that is one single cycle.
    std::mt19937_64 rng(12345);
    for (size_t i = count - 1; i > 0; --i) {
        std::uniform_int_distribution<size_t> pick(0, i - 1);
        std::swap(order[i], order[pick(rng)]);
    }
    for (size_t i = 0; i < count; ++i) nodes[i].next = &nodes[order[i]];

    Node* p = &nodes[0];
    for (size_t i = 0; i < count; ++i) p = p->next;  // warm-up: one full lap

    const long steps = 10'000'000;
    const auto start = Clock::now();
    for (long i = 0; i < steps; ++i) p = p->next;
    const double ns = ns_since(start);
    keep(p);
    emit("chase", static_cast<long long>(bytes), run, ns / steps);
}
