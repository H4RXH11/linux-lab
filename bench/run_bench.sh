#!/usr/bin/env bash
# Run all experiments. Works with the bash 3.2 that ships with macOS.
#   bench/run_bench.sh [cache_sweep stride branch false_sharing matmul]
# Environment: RUNS (kept runs per configuration, default 30), CXX, OUT
#
# Runs are interleaved: each round runs every configuration once, in a shuffled
# order, so that slow thermal drift does not favour whichever ran first.
# Round 0 is warm-up and is discarded.
set -euo pipefail
cd "$(dirname "$0")"

RUNS="${RUNS:-30}"
CXX="${CXX:-clang++}"
OUT="${OUT:-results}"
BIN=bin
mkdir -p "$BIN" "$OUT"

configs() {
    case "$1" in
    cache_sweep) # 4 KB to 256 MB in ~1.5x steps, rounded to 128-byte lines
        awk 'BEGIN { for (s = 4096; s < 268435456; s *= 1.5) printf "%d\n", int(s/128)*128
                     print 268435456 }' ;;
    stride) printf '%s\n' 1 2 4 8 16 32 64 128 256 ;;
    branch) printf '%s\n' random sorted ;;
    false_sharing) printf '%s\n' adjacent padded ;;
    matmul)
        printf '%s\n' "ijk 512" "ikj 512" "jki 512"
        for n in 128 192 256 384 768; do echo "ijk $n"; done ;;
    *) echo "unknown experiment: $1" >&2; return 1 ;;
    esac
}

record_environment() {
    {
        echo "date: $(date)"
        echo "uname: $(uname -mrs)"
        echo "compiler: $($CXX --version | head -1)"
        echo "kept runs per configuration: $RUNS"
        if command -v sysctl >/dev/null && [ "$(uname -s)" = Darwin ]; then
            sysctl -n machdep.cpu.brand_string
            sw_vers
            pmset -g batt
            pmset -g | grep -i lowpowermode || true
        fi
    } > "$OUT/env.txt"
    if [ "$(uname -s)" = Darwin ] && pmset -g batt | grep -q "Battery Power"; then
        echo "WARNING: running on battery. Plug in for publishable results." >&2
    fi
}

[ $# -gt 0 ] || set -- cache_sweep stride branch false_sharing matmul
record_environment

for exp in "$@"; do
    list=$(configs "$exp")
    echo "== $exp"
    "$CXX" -O2 -std=c++17 -Wall -Wextra -pthread "$exp.cpp" -o "$BIN/$exp"
    tmp="$OUT/$exp.csv.part"
    echo "config,n,run,value" > "$tmp"
    round=0
    while [ "$round" -le "$RUNS" ]; do
        printf '\r   round %d/%d ' "$round" "$RUNS"
        shuffled=$(echo "$list" | awk -v seed="$round" 'BEGIN { srand(seed + 1) } { print rand() "\t" $0 }' \
                   | sort -n | cut -f2-)
        while read -r cfg; do
            # shellcheck disable=SC2086  # a config may be two arguments
            line=$("$BIN/$exp" $cfg "$round" </dev/null)
            [ "$round" -eq 0 ] || echo "$line" >> "$tmp"
        done <<< "$shuffled"
        round=$((round + 1))
    done
    printf '\n'
    mv "$tmp" "$OUT/$exp.csv"   # only a complete run replaces old results
done
