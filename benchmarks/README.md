# Benchmarks & Test Tasks

This workspace member (`bloodyfast_benchmarks`) serves two purposes:

1. **Canonical reference code** — [reference_api.blood](reference_api.blood) demonstrates the idiomatic way to build a multi-router FastAPI-style service on `bloodyfast` (`@derive(http.Api)`, `@http.mount`, `@derive(http.Query)`, `@http.headers`, `http.With`, `OpenApiConfig`, `DocsConfig`, `FastApi.build()`, `bloodyfast.App`).
2. **CI correctness & performance gate** — [app_bench.blood](app_bench.blood) verifies functionality on every run using assertions and deterministic FNV-1a checksums checked against [sums.tsv](sums.tsv), while [tasks_tests.blood](tasks_tests.blood) executes acceptance scenarios tracked in [TASKS.md](TASKS.md).

## Commands

Run checks and acceptance tasks (`blood test` covers all workspace members):
```sh
./scripts/check.sh
```

Run benchmarks and verify golden checksums:
```sh
./scripts/bench.sh
```

Override sampling parameters for local performance comparisons:
```sh
BENCH_SAMPLES=10 BENCH_WARMUP_MS=100 BENCH_MIN_MS=100 ./scripts/bench.sh --save baseline
./scripts/bench.sh --compare baseline
```

Enable the local `pre-push` hook (runs `check.sh` + `bench.sh` before every `git push`):
```sh
sh ./scripts/install-hooks.sh
```

## Updating Golden Checksums

`sums.tsv` uses `bench_name<TAB>u64_decimal_checksum`. Only update a line when a change intentionally alters serialized output (JSON, HTML, status codes, or response payloads):

```sh
blood bench benchmarks --samples 3 --warmup-ms 25 --min-ms 25 --format=json
```

Inspect every changed output against `tasks_tests.blood` and `docs/fastapi-parity.md` before updating `sums.tsv`.

## Enforcement in CI / GitHub

- `.github/workflows/ci.yml` runs `./scripts/check.sh` and `./scripts/bench.sh` on every `push` and `pull_request`.
- Any assertion failure, crash, or checksum mismatch exits non-zero and fails the `verify` job.
- To block direct pushes and PR merges on GitHub itself when `verify` fails, enable a branch protection rule / ruleset on protected branches requiring the `verify` status check to pass.
