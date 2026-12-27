#!/usr/bin/env sh
set -eu

if ! command -v blood >/dev/null 2>&1 && [ -x "$HOME/.blood/bin/blood" ]; then
  PATH="$HOME/.blood/bin:$PATH"
  export PATH
fi

samples="${BENCH_SAMPLES:-3}"
warmup_ms="${BENCH_WARMUP_MS:-25}"
min_ms="${BENCH_MIN_MS:-25}"

echo "==> blood bench benchmarks --sums benchmarks/sums.tsv"
blood bench benchmarks \
  --samples "$samples" \
  --warmup-ms "$warmup_ms" \
  --min-ms "$min_ms" \
  --sums benchmarks/sums.tsv \
  "$@"
