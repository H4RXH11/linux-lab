// Experiment 1b: cost per touched element when reading every k-th int of 128 MB.
//   stride <k> <run>    value = ns per touched element
#include "common.hpp"
#include <vector>

int main(int argc, char** argv) {
    if (argc != 3) return std::fprintf(stderr, "usage: %s <stride> <run>\n", argv[0]), 2;
    prefer_fast_cores();
    const size_t k = std::strtoull(argv[1], nullptr, 10);
    const int run = std::atoi(argv[2]);
    if (k == 0) return 2;

    const size_t n = (128u << 20) / sizeof(int);
    std::vector<int> data(n, 1);  // writing every element also maps every page

    long long sum = 0;
    const auto start = Clock::now();
    // Without this, stride 1 gets SIMD loads and is not comparable to the rest.
#if defined(__clang__)
#pragma clang loop vectorize(disable) interleave(disable) unroll(disable)
#endif
    for (size_t i = 0; i < n; i += k) sum += data[i];
    const double ns = ns_since(start);
    keep(sum);
    emit("stride", static_cast<long long>(k), run, ns / static_cast<double>((n + k - 1) / k));
}
