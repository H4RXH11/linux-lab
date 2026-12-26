// Experiment 2: branch prediction, the same values in random or sorted order.
//   branch <random|sorted> <run>    value = ms
//
// The data is 128 different blocks of 32K values. Reusing one block would let a
// large branch predictor memorise the "random" pattern and hide the effect.
#include "common.hpp"
#include <algorithm>
#include <cstring>
#include <random>
#include <vector>

// A real call with a side effect cannot be turned into a conditional select.
__attribute__((noinline)) static uint64_t add_value(uint64_t sum, unsigned v) {
    asm volatile("");
    return sum + v;
}

int main(int argc, char** argv) {
    if (argc != 3) return std::fprintf(stderr, "usage: %s <random|sorted> <run>\n", argv[0]), 2;
    prefer_fast_cores();
    const bool sorted = std::strcmp(argv[1], "sorted") == 0;
    if (!sorted && std::strcmp(argv[1], "random") != 0) return 2;
    const int run = std::atoi(argv[2]);

    constexpr size_t block = 32768, blocks = 128;
    std::vector<uint8_t> data(block * blocks);
    std::mt19937 rng(2024);
    for (auto& v : data) v = static_cast<uint8_t>(rng() & 255);
    if (sorted)
        for (size_t b = 0; b < blocks; ++b)
            std::sort(data.begin() + b * block, data.begin() + (b + 1) * block);

    auto pass = [&](uint64_t sum) {
        for (uint8_t v : data)
            if (v >= 128) sum = add_value(sum, v);
        return sum;
    };

    uint64_t sum = pass(0);  // warm-up
    keep(sum);
    const auto start = Clock::now();
    for (int i = 0; i < 16; ++i) {
        sum = pass(sum);
        keep(sum);
    }
    const double ms = ns_since(start) / 1e6;
    emit(sorted ? "sorted" : "random", static_cast<long long>(block), run, ms);
}
