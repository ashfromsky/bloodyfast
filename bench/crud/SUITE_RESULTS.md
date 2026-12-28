# 10-Scenario CRUD Benchmark Suite Results

Generated: `2026-12-28 09:53 UTC`  
Raw data: [`suite_results.csv`](suite_results.csv) (40 rows: 10 scenarios × 4 configurations, `fail=0` on all runs, `verify.py` `PASS` on all 4 servers).

## Environment & Configuration

- **CPU:** AMD Ryzen 5 5600X 6-Core Processor (6 physical cores / 12 logical CPUs)
- **RAM:** 15Gi
- **OS / Kernel:** Linux 7.3.9-arch1-1
- **Blood:** `blood 0.0.25 (store vintage #e480e909)` (`blood build --release`)
- **Rust / Cargo:** `rustc 1.100.1 (20ddd0171 2026-11-25)` / `cargo 1.100.1 (3acc79c0c 2026-11-05)` (`cargo build --release`)
- **Python / Stack:** `Python 3.13.16` (fastapi `0.169.1`, uvicorn `0.58.0`, pydantic `2.14.4`; `--no-access-log --log-level warning`)
- **Load generator:** `bench/crud/loadgen.go` (`go1.27.5-X:nodwarf5`, HTTP/1.1 keep-alive)
- **Parameters:** warmup `2s`, measure `5s`, sequential runs on `127.0.0.1:8000` (`c=64` for `01`–`09`, `c=256` for `10`)

## Summary Matrix (RPS / p50 / p99 / fail)

| Scenario | `bloodyfast (WORKERS=1)` | `bloodyfast (WORKERS=6)` | `axum` (Tokio multi-thread) | `fastapi` (uvicorn 1w) | `6w / axum` | `6w / fastapi` |
| --- | --- | --- | --- | --- | --- | --- |
| `01_health` (`GET /health`, `200`, `c=64`) | 194,359 / 0.358 / 0.501 ms / 0 | **693,590** / 0.077 / 0.297 ms / 0 | 383,863 / 0.152 / 0.485 ms / 0 | 4,195 / 15.100 / 17.700 ms / 0 | `1.81x` | `165.3x` |
| `02_get_item` (`GET /items/1`, `200`, `c=64`) | 181,876 / 0.384 / 0.563 ms / 0 | **673,894** / 0.083 / 0.282 ms / 0 | 380,672 / 0.154 / 0.477 ms / 0 | 3,909 / 16.100 / 19.800 ms / 0 | `1.77x` | `172.4x` |
| `03_list_items` (`GET /items`, `200`, `c=64`) | 188,377 / 0.369 / 0.493 ms / 0 | **670,881** / 0.083 / 0.291 ms / 0 | 380,315 / 0.154 / 0.474 ms / 0 | 4,072 / 15.500 / 18.700 ms / 0 | `1.76x` | `164.7x` |
| `04_not_found_404` (`GET /items/99999`, `404`, `c=64`) | 179,105 / 0.386 / 0.511 ms / 0 | **635,666** / 0.086 / 0.319 ms / 0 | 375,506 / 0.156 / 0.483 ms / 0 | 4,642 / 13.500 / 21.700 ms / 0 | `1.69x` | `137.0x` |
| `05_auth_reject_401` (`POST /items`, `401`, `c=64`) | 181,550 / 0.385 / 0.505 ms / 0 | **650,965** / 0.086 / 0.302 ms / 0 | 367,637 / 0.160 / 0.472 ms / 0 | 3,968 / 15.800 / 25.500 ms / 0 | `1.77x` | `164.1x` |
| `06_validation_422` (`POST /items`, `422`, `c=64`) | 148,984 / 0.461 / 0.600 ms / 0 | **529,420** / 0.101 / 0.353 ms / 0 | 314,486 / 0.187 / 0.537 ms / 0 | 3,423 / 18.400 / 27.000 ms / 0 | `1.68x` | `154.6x` |
| `07_write_put_200` (`PUT /items/1`, `200`, `c=64`) | 177,225 / 0.391 / 0.514 ms / 0 | **632,865** / 0.088 / 0.318 ms / 0 | 342,633 / 0.170 / 0.535 ms / 0 | 2,727 / 23.300 / 26.100 ms / 0 | `1.85x` | `232.0x` |
| `08_cors_preflight` (`OPTIONS /items`, `204/200`, `c=64`) | 185,796 / 0.375 / 0.498 ms / 0 | **665,726** / 0.082 / 0.290 ms / 0 | 395,398 / 0.147 / 0.465 ms / 0 | 9,560 / 6.633 / 8.082 ms / 0 | `1.68x` | `69.6x` |
| `09_openapi_json` (`GET /openapi.json`, `200`, `c=64`) | 177,703 / 0.403 / 0.554 ms / 0 | **608,974** / 0.090 / 0.325 ms / 0 | 278,742 / 0.215 / 0.568 ms / 0 | 7,108 / 8.922 / 10.000 ms / 0 | `2.18x` | `85.7x` |
| `10_high_conc_256` (`GET /items/1`, `200`, `c=256`) | 186,588 / 1.503 / 1.748 ms / 0 | **705,262** / 0.301 / 1.613 ms / 0 | 466,831 / 0.499 / 1.440 ms / 0 | 3,801 / 66.700 / 83.400 ms / 0 | `1.51x` | `185.5x` |

Full `p95_ms` and per-scenario `rss_before_mb` / `rss_after_mb` are recorded in [`suite_results.csv`](suite_results.csv).

## RSS & Tail Latency (`p99 / p50`) Summary

| Configuration | RSS idle (post-verify) | RSS `07_write_put_200` (before → after) | RSS final (after `c=256`) | `p99 / p50` (`c=64`, `01`–`09`) | `p99 / p50` (`10_high_conc_256`) |
| --- | --- | --- | --- | --- | --- |
| `bloodyfast_1w` | 3.2 MiB | 3.5 → 3.5 MiB | 4.6 MiB | `1.30`–`1.47` | `1.16` |
| `bloodyfast_6w` | 4.5 MiB | 4.9 → 4.9 MiB | 6.1 MiB | `3.40`–`3.86` | `5.36` |
| `axum` | 5.1 MiB | 9.0 → 9.0 MiB | 14.0 MiB | `2.64`–`3.19` | `2.89` |
| `fastapi` | 48.0 MiB | 51.4 → 51.5 MiB | 56.7 MiB | `1.12`–`1.61` | `1.25` |

## Аналитическая выборка

- **Лидерство `bloodyfast (6w)` во всех 10 сценариях:** по throughput `bloodyfast_6w` опережает `axum` (Tokio `rt-multi-thread`, 12 логических CPU) на **`1.51x`–`2.18x`** и `fastapi` (1 worker) на **`69.6x`–`232.0x`**. Максимальный отрыв от `axum` — на `09_openapi_json` (`2.18x`: 608,974 vs 278,742 RPS) и `07_write_put_200` (`1.85x`: 632,865 vs 342,633 RPS); от `fastapi` — на `07_write_put_200` (`232.0x`) и `10_high_conc_256` (`185.5x`). Масштабирование `6w / 1w` стабильно держится в диапазоне **`3.43x`–`3.78x`** на 6 физических ядрах (включая `07_write_put_200` с общим `Mutex<ItemState>`: `3.57x`).
- **Главное относительное проседание `bloodyfast` — `06_validation_422` (`-23.7%` к `01_health` на `6w`, `-23.3%` на `1w`):** на пути `POST /items` с невалидным JSON (`529,420 RPS` на `6w`) выполняются `BearerGuard`, парсинг `ItemInput`, 3 проверки `Validator` со сборкой списка ошибок и сериализация RFC 9457 Problem Details (`307 B` — идентично `axum`, который проседает на `-18.1%`, и `fastapi` на `-18.4%`).
- **`09_openapi_json`: умеренная просадка `bloodyfast_6w` (`-12.2%`) при максимальном отрыве от `axum` (`2.18x`):** `bloodyfast` отдаёт заранее сериализованную строку `docs.openapi_json`, но вынужден клонировать `4,230 B` на каждый запрос (ограничение `pkg/http` `v0.0.25`: `http.Body.Text(str)` принимает только owned `str`). При этом `axum` теряет **`-27.4%`** (383,863 → 278,742 RPS), несмотря на меньший размер схемы (`2,873 B`), из-за отдачи `/openapi.json` через `utoipa-swagger-ui` поверх слоёв `tower-http`.
- **Мутекс-запись `07_write_put_200` не течёт по памяти и слабо бьёт по нативным серверам:** `bloodyfast_6w` теряет `-8.8%` к `01_health` (`632,865 RPS`), `bloodyfast_1w` — `-8.8%`, `axum` — `-10.7%`, тогда как `fastapi` проседает на `-35.0%` (`2,727 RPS`, из-за `threading.Lock`, Pydantic-валидации и синхронного `def`-хендлера в AnyIO threadpool). За весь прогон `PUT` RSS остался неизменным у `bloodyfast_1w` (`3.5 → 3.5 MiB`), `bloodyfast_6w` (`4.9 → 4.9 MiB`) и `axum` (`9.0 → 9.0 MiB`), и вырос лишь на `+0.1 MiB` у `fastapi` (`51.4 → 51.5 MiB`).
- **Деградация tail latency `bloodyfast_6w` под `10_high_conc_256` (`c=256`):** throughput растёт до `705,262 RPS` (`+4.7%` к `02_get_item`), а `p50` остаётся ниже `axum` (`0.301` vs `0.499 ms`), но это единственный сценарий, где `p99` у `bloodyfast_6w` выше, чем у `axum` (`1.613` vs `1.440 ms`), а `p99 / p50` подскакивает с `3.40` до **`5.36`** (при `p95 = 0.689 ms`). У `axum` разрыв по RPS на `c=256` сокращается с `1.77x` до `1.51x` (`+22.6%` RPS, `p99 / p50 = 2.89`), так как work-stealing Tokio на 12 потоках лучше сглаживает всплески очередей, чем статическое распределение 256 keep-alive соединений по 6 `SO_REUSEPORT` `io_uring`-шардам на одном хосте с `loadgen`.
- **Стабильность tail latency (`p99 / p50`) при `c=64`:** самый ровный нативный хвост у `bloodyfast_1w` (`1.30`–`1.47`, `p99` `0.493`–`0.600 ms`, один `io_uring`-цикл без межпоточной конкуренции). У `bloodyfast_6w` отношение выше (`3.40`–`3.86`) из-за сверхнизкой медианы (`0.077`–`0.101 ms`) и конкуренции шардов с `go-loadgen`, но абсолютный `p99` (`0.282`–`0.353 ms`) на 30–40% ниже, чем у `axum` (`0.465`–`0.568 ms`). У `fastapi` хвост узкий относительно медианы (`1.12`–`1.61`), но на два порядка медленнее (`p99` `8.082`–`27.000 ms`; на `08_cors_preflight` и `09_openapi_json` `fastapi` быстрее собственного `/health`, потому что ASGI middleware и кеш `openapi()` отвечают в event loop без threadpool).
- **Потребление памяти (RSS):** к концу всех 10 сценариев (после `c=256`) `bloodyfast_1w` занимает `4.6 MiB` (`+1.4 MiB` к idle), `bloodyfast_6w` — `6.1 MiB` (`+1.6 MiB`), что в **`2.30x`** меньше `axum` (`14.0 MiB`, скачок `9.8 → 14.0 MiB` на `c=256`) и в **`9.30x`** меньше `fastapi` (`56.7 MiB`, `51.5 → 56.7 MiB` на `c=256`).

## Methodology Notes

- `OPTIONS /items` (`08_cors_preflight`) возвращает `204 No Content` (`0 B`) у `bloodyfast`, `200 OK` (`0 B`) у `axum` (`tower-http`) и `200 OK` (`2 B`, `"OK"`) у `fastapi` (Starlette `CORSMiddleware`) — все варианты соответствуют `bench/crud/verify.py` (`st in (200, 204)`), поэтому `run_suite.sh` передаёт фактический `-expect-status` для каждого сервера без изменения контракта API.
- Размеры тел ответов по сценариям: `01_health` (`15 B`), `02_get_item` (`53 B`), `03_list_items` (`110 B`), `07_write_put_200` (`52 B`) идентичны на всех трёх серверах; `04_not_found_404` (`34 / 55 / 22 B`), `05_auth_reject_401` (`66 / 66 / 30 B`), `06_validation_422` (`307 / 307 / 256 B`), `09_openapi_json` (`4,230 / 2,873 / 3,857 B`) указаны в порядке `bloodyfast / axum / fastapi`.
- В `bench/crud/fastapi/main.py` CRUD-обработчики объявлены как синхронные `def` (соответствует оригинальному бенчмарку и `verify.py`), поэтому Starlette/FastAPI исполняет их через AnyIO threadpool.
- Все 4 конфигурации запускаются строго последовательно с `verify.py` перед замером и общим состоянием `ItemStore` / `Arc<Mutex<ItemState>>` / `threading.Lock`.
