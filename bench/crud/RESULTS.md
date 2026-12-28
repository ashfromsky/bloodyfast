# CRUD Benchmark Results

Generated: `2026-12-28 09:38 UTC` (official `run_bench.sh` run; baseline: `2026-12-28 09:17 UTC`)

## Environment & Configuration

- **CPU:** AMD Ryzen 5 5600X 6-Core Processor (6 physical cores / 12 logical CPUs)
- **RAM:** 15Gi
- **OS / Kernel:** Linux 7.3.9-arch1-1
- **Blood:** `blood 0.0.25 (store vintage #e480e909)` (`blood build --release`)
- **Rust / Cargo:** `rustc 1.100.1 (20ddd0171 2026-11-25)` / `cargo 1.100.1 (3acc79c0c 2026-11-05)` (`cargo build --release`)
- **Python / Stack:** `Python 3.13.16` (fastapi 0.169.1, uvicorn 0.58.0, pydantic 2.14.4; `uvicorn --no-access-log --log-level warning`)
- **Load generator:** `go-loadgen` (`bench/crud/loadgen.go (go1.27.5-X:nodwarf5, HTTP/1.1 keep-alive)`)
- **Parameters:** concurrency `64`, warmup `3s`, measure `10s`, HTTP/1.1 keep-alive, sequential runs

## Results (10s Official Runs)

| Server | Parity | `GET /health` | `GET /items/1` | `GET /openapi.json` | RSS (idle / after) | Binary size | LOC (non-blank / total) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `bloodyfast` (`WORKERS=1`) | PASS | 189,669 RPS (p50 0.379 ms, p99 0.549 ms, fail 0) | 181,989 RPS (p50 0.387 ms, p99 0.543 ms, fail 0) | 174,892 RPS (p50 0.408 ms, p99 0.563 ms, fail 0) | 3.2 / 3.8 MiB | 1.13 MiB (1,188,832 B) | 326 / 357 |
| `bloodyfast` (`WORKERS=6`, `SO_REUSEPORT` + `io_uring`) | PASS | 662,763 RPS (p50 0.080 ms, p99 0.367 ms, fail 0) | 642,561 RPS (p50 0.083 ms, p99 0.362 ms, fail 0) | 554,965 RPS (p50 0.092 ms, p99 0.532 ms, fail 0) | 4.5 / 6.1 MiB* | 1.13 MiB (1,188,832 B) | 326 / 357 |
| `bloodyfast` (`WORKERS=12`, `SO_REUSEPORT` + `io_uring`) | PASS | 576,521 RPS (p50 0.053 ms, p99 1.141 ms, fail 0) | 540,849 RPS (p50 0.062 ms, p99 1.003 ms, fail 0) | 486,760 RPS (p50 0.069 ms, p99 1.111 ms, fail 0) | 5.9 / 7.7 MiB* | 1.13 MiB (1,188,832 B) | 326 / 357 |
| `fastapi` (single-worker `uvicorn`) | PASS | 3,950 RPS (p50 15.800 ms, p99 22.800 ms, fail 0) | 3,877 RPS (p50 16.200 ms, p99 20.500 ms, fail 0) | 7,188 RPS (p50 8.801 ms, p99 10.300 ms, fail 0) | 48.0 / 51.0 MiB | N/A (Python) | 120 / 148 |
| `axum` (Tokio `rt-multi-thread`, 12 logical CPUs) | PASS | 388,519 RPS (p50 0.150 ms, p99 0.471 ms, fail 0) | 385,188 RPS (p50 0.153 ms, p99 0.474 ms, fail 0) | 269,589 RPS (p50 0.219 ms, p99 0.635 ms, fail 0) | 5.0 / 8.8 MiB | 13.75 MiB (14,420,880 B) | 173 / 197 |

\* RSS "after" for `WORKERS=6`/`12` also includes an additional 10s `GET /docs` run (`518,045 RPS`, p50 `0.108 ms`, p99 `0.424 ms` on `WORKERS=6`; `451,178 RPS`, p50 `0.085 ms`, p99 `1.078 ms` on `WORKERS=12`).

## Было vs Стало (`bloodyfast`)

| Variant | `GET /health` | `GET /items/1` | `GET /openapi.json` | `GET /docs` | RSS (idle / after) | Binary size |
| --- | --- | --- | --- | --- | --- | --- |
| **Было** (10s, `09:17 UTC`, `1w`) | 190,975 RPS (p50 0.365 ms, p99 0.518 ms) | 182,212 RPS (p50 0.383 ms, p99 0.509 ms) | 172,638 RPS (p50 0.413 ms, p99 0.562 ms) | N/A | 3.2 / 3.7 MiB | 1.09 MiB (1,142,088 B) |
| **Стало** (10s, `09:38 UTC`, `WORKERS=1`, default `--release`) | 189,669 RPS (p50 0.379 ms, p99 0.549 ms) | 181,989 RPS (p50 0.387 ms, p99 0.543 ms) | 174,892 RPS (p50 0.408 ms, p99 0.563 ms) | N/A | 3.2 / 3.8 MiB | 1.13 MiB (1,188,832 B) |
| **Стало** (10s, `WORKERS=1`, `--opt 3 --lto thin`) | 199,811 RPS (p50 0.350 ms, p99 0.498 ms) | 187,906 RPS (p50 0.371 ms, p99 0.529 ms) | 174,965 RPS (p50 0.406 ms, p99 0.600 ms) | 145,672 RPS (p50 0.499 ms, p99 0.740 ms) | 3.3 / 4.5 MiB | 1.20 MiB (1,259,608 B) |
| **Стало** (10s, `WORKERS=6`, default `--release`) | **662,763 RPS** (p50 **0.080 ms**, p99 **0.367 ms**) | **642,561 RPS** (p50 **0.083 ms**, p99 **0.362 ms**) | **554,965 RPS** (p50 **0.092 ms**, p99 **0.532 ms**) | **518,045 RPS** (p50 **0.108 ms**, p99 **0.424 ms**) | 4.5 / 6.1 MiB | 1.13 MiB (1,188,832 B) |
| **Стало** (10s, `WORKERS=6`, `--opt 3 --lto thin`) | 620,778 RPS (p50 0.076 ms, p99 0.616 ms) | 626,572 RPS (p50 0.082 ms, p99 0.426 ms) | 575,715 RPS (p50 0.091 ms, p99 0.482 ms) | 477,304 RPS (p50 0.104 ms, p99 0.630 ms) | 4.6 / 6.0 MiB | 1.20 MiB (1,259,608 B) |

Isolated 5s A/B for `src/app.blood` + `src/cors.blood` (identical `blood build --release`, `WORKERS=1`, before adding `PoolTasks`):
- `GET /health`: `190,608` -> `194,986 RPS` (`+2.3%`, p99 `0.519` -> `0.486 ms`)
- `GET /items/1`: `180,233` -> `185,199 RPS` (`+2.8%`, p99 `0.557` -> `0.500 ms`)
- `GET /openapi.json`: `172,407` -> `178,236 RPS` (`+3.4%`, p99 `0.575` -> `0.556 ms`)
- `GET /docs`: `145,322` -> `151,843 RPS` (`+4.5%`, p99 `0.662` -> `0.645 ms`)

In-memory `blood bench` delta from `src/errors.blood` + `src/validation_layer.blood`:
- `bench_app_crud_roundtrip`: `18,242` -> `17,459 ns/iter` (`-4.3%`)
- `bench_validation_422`: `10,087` -> `9,792.5 ns/iter` (`-2.9%`)

## Methodology Notes

- Servers run strictly one at a time on `127.0.0.1` with access logging disabled.
- `bench/crud/verify.py` executes against each live server before warmup and measurement.
- The `09:38 UTC` `run_bench.sh` pass showed slight host jitter across all three servers relative to `09:17 UTC` (`fastapi` `/health` `-6.3%`, `axum` `/openapi.json` `-5.8%`).
- `bloodyfast` uses `http.serve` (single-process `io_uring` reactor on Linux) when `WORKERS=1` and `SO_REUSEPORT` (`http.listen_reuseport_on` + `std.tasks.PoolTasks` + per-shard `http.serve_on` `io_uring` reactors) when `WORKERS>1`; `axum` uses Tokio `rt-multi-thread` (default worker threads = logical CPUs); `fastapi` uses single-worker `uvicorn`.
- `WORKERS=6` (matching the 6 physical cores) outperformed `WORKERS=12` because `go-loadgen` shares the same host and competes for SMT sibling threads at 12 workers (lowering p50 but raising p99 from `~0.36 ms` to `~1.1 ms`).
- `axum` binary size (13.75 MiB) includes embedded Swagger UI assets from `utoipa-swagger-ui`; `bloodyfast` (1.13 MiB) and `fastapi` serve HTML referencing Swagger UI CDN URLs.
- `bloodyfast` `App` (`http.App` + `io_uring`) must still clone `docs.openapi_json` (`4,230 B`), `docs.docs_html` (`16,040 B`), and `docs.redoc_html` (`606 B`) per request because `pkg/http` `v0.0.25` `http.Body.Text(str)` accepts only owned `str` (no `view str`, `Shared<str>`, or `Bytes`, and no `io_uring` entry point for `http.Handler` / `PreparedReply`).
- `oha`, `wrk`, and `hey` were not installed on this machine; `bench/crud/loadgen.go` provides fair HTTP/1.1 keep-alive connections across all three servers (avoiding `ab -k`'s HTTP/1.0 keep-alive incompatibility with `uvicorn`/`h11`) with microsecond-level percentile histograms.
