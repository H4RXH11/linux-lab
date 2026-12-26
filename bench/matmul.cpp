// Experiment 4: the same matrix product with three loop orders.
//   matmul <ijk|ikj|jki> <N> <run>    value = ms
#include "common.hpp"
#include <cstring>
#include <vector>

int main(int argc, char** argv) {
    if (argc != 4) return std::fprintf(stderr, "usage: %s <ijk|ikj|jki> <N> <run>\n", argv[0]), 2;
    prefer_fast_cores();
    const char* order = argv[1];
    const size_t n = std::strtoull(argv[2], nullptr, 10);
    const int run = std::atoi(argv[3]);
    if (n == 0) return 2;

    std::vector<double> a(n * n), b(n * n), c(n * n, 0.0);
    for (size_t i = 0; i < n * n; ++i) {
        a[i] = static_cast<double>(i % 7) + 1.0;
        b[i] = static_cast<double>(i % 5) + 1.0;
    }

    const auto start = Clock::now();
    if (std::strcmp(order, "ijk") == 0) {
        for (size_t i = 0; i < n; ++i)
            for (size_t j = 0; j < n; ++j) {
                double s = 0.0;
                for (size_t k = 0; k < n; ++k) s += a[i * n + k] * b[k * n + j];
                c[i * n + j] = s;
            }
    } else if (std::strcmp(order, "ikj") == 0) {
        for (size_t i = 0; i < n; ++i)
            for (size_t k = 0; k < n; ++k) {
                const double r = a[i * n + k];
                for (size_t j = 0; j < n; ++j) c[i * n + j] += r * b[k * n + j];
            }
    } else if (std::strcmp(order, "jki") == 0) {
        for (size_t j = 0; j < n; ++j)
            for (size_t k = 0; k < n; ++k) {
                const double r = b[k * n + j];
                for (size_t i = 0; i < n; ++i) c[i * n + j] += a[i * n + k] * r;
            }
    } else {
        return 2;
    }
    const double ms = ns_since(start) / 1e6;

    double check = 0.0;
    for (double v : c) check += v;
    keep(check);
    emit(order, static_cast<long long>(n), run, ms);
}
