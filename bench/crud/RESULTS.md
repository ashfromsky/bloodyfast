# CRUD Benchmark Results

Generated: `2026-12-28 09:17 UTC`

## Environment & Configuration

- **CPU:** AMD Ryzen 5 5600X 6-Core Processor (12 logical CPUs)
- **RAM:** 15Gi
- **OS / Kernel:** Linux 7.3.9-arch1-1
- **Blood:** `blood 0.0.25 (store vintage #e480e909)` (`blood build --release`)
- **Rust / Cargo:** `rustc 1.100.1 (20ddd0171 2026-11-25)` / `cargo 1.100.1 (3acc79c0c 2026-11-05)` (`cargo build --release`)
- **Python / Stack:** `Python 3.13.16` (fastapi 0.169.1, uvicorn 0.58.0, pydantic 2.14.4; `uvicorn --no-access-log --log-level warning`)
- **Load generator:** `go-loadgen` (`bench/crud/loadgen.go (go1.27.5-X:nodwarf5, HTTP/1.1 keep-alive)`)
- **Parameters:** concurrency `64`, warmup `3s`, measure `10s`, HTTP/1.1 keep-alive, sequential runs

## Results

| Server | Parity | `GET /health` | `GET /items/1` | `GET /openapi.json` | RSS (idle / after) | Binary size | LOC (non-blank / total) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `bloodyfast` | PASS | 190,975 RPS (p50 0.365 ms, p99 0.518 ms, fail 0) | 182,212 RPS (p50 0.383 ms, p99 0.509 ms, fail 0) | 172,638 RPS (p50 0.413 ms, p99 0.562 ms, fail 0) | 3.2 / 3.7 MiB | 1.09 MiB (1,142,088 B) | 250 / 277 |
| `fastapi` | PASS | 4,214 RPS (p50 15.000 ms, p99 18.000 ms, fail 0) | 3,963 RPS (p50 16.000 ms, p99 19.100 ms, fail 0) | 7,037 RPS (p50 8.960 ms, p99 10.600 ms, fail 0) | 47.9 / 50.9 MiB | N/A (Python) | 120 / 148 |
| `axum` | PASS | 392,778 RPS (p50 0.149 ms, p99 0.463 ms, fail 0) | 384,667 RPS (p50 0.153 ms, p99 0.464 ms, fail 0) | 286,221 RPS (p50 0.210 ms, p99 0.562 ms, fail 0) | 5.2 / 9.0 MiB | 13.75 MiB (14,420,880 B) | 173 / 197 |

## Methodology Notes

- Servers run strictly one at a time on `127.0.0.1` with access logging disabled.
- `bench/crud/verify.py` executes against each live server before warmup and measurement.
- `bloodyfast` uses `http.serve` (single-process `io_uring` reactor on Linux); `axum` uses Tokio `rt-multi-thread` (default worker threads = logical CPUs); `fastapi` uses single-worker `uvicorn`.
- `axum` binary size (13.75 MiB) includes embedded Swagger UI assets from `utoipa-swagger-ui`; `bloodyfast` (1.09 MiB) and `fastapi` serve HTML referencing Swagger UI CDN URLs.
- `fastapi` serves `/openapi.json` faster than `/health` and `/items/1` because FastAPI caches the generated OpenAPI JSON response and skips Pydantic response-model work.
- `oha`, `wrk`, and `hey` were not installed on this machine; `bench/crud/loadgen.go` provides fair HTTP/1.1 keep-alive connections across all three servers (avoiding `ab -k`'s HTTP/1.0 keep-alive incompatibility with `uvicorn`/`h11`) with microsecond-level percentile histograms.
