<div align="center">

<img src="docs/assets/banner.png" alt="BloodyFast — APIs, bled dry." width="100%">

<br>

<img src="docs/assets/logo.svg" alt="BloodyFast" width="220">

**FastAPI, rebuilt in Blood.**

A lightweight FastAPI-style API layer over `pkg/http`, `std.Json`, `std.JsonSchema`, `where` refinements, and `needs`/`provide`.

<p>
  <a href="https://github.com/ashfromsky/bloodyfast/actions/workflows/ci.yml"><img src="https://github.com/ashfromsky/bloodyfast/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/blood-v0.0.25-DC1F3A" alt="Blood v0.0.25">
  <img src="https://img.shields.io/badge/status-alpha-FF3848" alt="Alpha">
  <img src="https://img.shields.io/badge/OpenAPI-3.1.0-1B080C" alt="OpenAPI 3.1.0">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-330D14" alt="MIT License"></a>
</p>

[Install](#install) · [Quickstart](#quickstart) · [How it works](#why-bloodyfast--architecture) · [Benchmarks](#benchmarks) · [Roadmap](#roadmap) · [Examples](#in-code) · [Parity matrix](docs/fastapi-parity.md) · [Contributing](CONTRIBUTING.md)

</div>

> [!NOTE]
> Early alpha (`0.1.0`) targeting Blood **`v0.0.25`**. `bloodyfast` uses original [FastAPI](https://fastapi.tiangolo.com/) as a behavioral specification — without porting Python runtime internals. APIs will evolve before `1.0`. Do not use in production without your own review.

## What's included

- **Native `pkg/http` foundation** — routing, path/query/query-struct/header/cookie/body/form parsing, typed `@derive(http.Api)` service contracts, explicit HTTP statuses (`http.With<T>`), `needs`/`provide` dependency injection, and zero-socket loopback tests.
- **OpenAPI `3.1.0` generator** (`src/openapi/`) — `ApiDoc`, `OpenApiConfig`, `OpenApiServer`, `OpenApiTag`, `OperationMeta`, `ExtraResponse`, `prefix_contract`, and `SchemaRegistry` emitting `info`, `servers`, `tags`, `paths`, `parameters` (incl. query-struct expansion), `requestBody`, `responses` (`2xx`, `422` `ValidationProblem`, `default` RFC 9457 `ProblemDetails`), `components.schemas` with `$ref` JSON Pointer escaping, and `components.securitySchemes`.
- **Interactive docs & agent digest out of the box** (`src/docs.blood`, `src/swagger_theme.blood`, `src/llms.blood`, `src/app.blood`):
  - `GET /openapi.json` — pre-rendered OpenAPI `3.1.0` JSON (disableable)
  - `GET /docs` — **Swagger UI** with the animated BloodyFast dark-crimson theme by default (`swagger_theme: .Default` to opt out), or **Scalar** (`docs_ui: .Scalar`)
  - `GET /redoc` — **ReDoc**
  - `GET /llms.txt` — compact agent-friendly API digest via `.with_llms_txt()`
  - All embedded JSON/script values escaped through `html.escape_attr`, `html.escape_text`, and `html.escape_js_value`.
- **Structured `422` validation & responses** (`src/validation.blood`, `src/validation_layer.blood`, `src/responses.blood`) — FastAPI-compatible `ValidationError` (`loc`, `msg`, `type`), RFC 9457 `ValidationProblem`, multi-field accumulating `Validator`, opt-in `Validation422` layer, `HttpError` + problem constructors (`bad_request`, `not_found`, `conflict`, `too_many_requests`, `internal_error`), and redirect helpers (`redirect`, `redirect_see_other`, `redirect_permanent`).
- **Security schemes & auth guards** (`src/security.blood`) — `SecurityScheme` (`HttpBearer`, `ApiKey` in header/query/cookie), `AuthPolicy`, `BearerAuth`, `ApiKeyAuth`, `secure_eq`, `forbidden`, `FastApi`/`ApiDoc` `.with_bearer_auth` / `.with_api_key_auth` / `.with_security_scheme`, operation-level `security` gated by `public: true`, plus `extract_bearer`, `extract_api_key`, `unauthorized_bearer`, and `unauthorized_api_key`.
- **Middleware, serving & DX presets** (`src/cors.blood`, `src/errors.blood`, `src/logging.blood`, `src/serve.blood`, `src/app.blood`) — fail-closed `Cors` over `http.CorsConfig` (plus `cors_permissive()`), RFC 9457 `ErrorFormat` (`http.ProblemPolicy.Redact` default for `5xx`), secret-safe `RequestLog` (`std.Log` + monotonic `std.sys.Clock`, omits query strings and headers), `ServeConfig` (`from_env`) with `SO_REUSEPORT` multi-worker `serve`, built-in `.with_health("/health")` / `.with_health_openapi(...)`, `.with_defaults()`, and unified flat `bloodyfast.App`.
- **Zero-socket test kit & contract checks** (`src/testclient.blood`, `src/contract.blood`) — `TestClient` (`get`, `head`, `delete`, `options`, `post_json`, `put_json`, `patch_json`, `post_bytes`, `post_form`, `with_bearer`, `with_api_key`, `with_cookie`), chainable `TestResponse` assertions, and `verify_openapi_contract` / `verify_contract`.

See [`docs/fastapi-parity.md`](docs/fastapi-parity.md) for full parity status and roadmap.

## Why BloodyFast & Architecture

`bloodyfast` is **not** a line-by-line port of Python FastAPI. There is no `APIRoute` reflection graph, no runtime `Dependant` solver, and no interpreter overhead.

- **Compile-time route contracts (`@derive(http.Api)`)** — Declare routes, HTTP verbs, query structs, headers, cookies, bodies, status codes, and typed error enums (`fails { ItemError }`) once as a Blood `service`. The compiler generates the router table, wire decoder/encoder, typed loopback client, and `ApiContract` metadata feeding OpenAPI `3.1.0`.
- **Explicit algebraic effects instead of magic DI** — Handlers and middleware declare dependencies in `needs { ... }` (e.g., `http.App`, `std.sys.Clock`, `std.Log`, your store/repository). Production wires live layers; tests swap fakes cleanly via `provide { ... }` — zero global mutable state, zero sockets (`http.Call.Loopback` / `TestClient`).
- **Thin, unidirectional layers over `pkg/http`** — Everything lives in flat `namespace bloodyfast` and respects strict one-way boundaries:
  - *Types & errors* (`src/errors.blood`, `src/validation.blood`, `src/security.blood`, `src/responses.blood`) have zero dependency on routing or `FastApi`.
  - *Pure generators* (`src/openapi/`, `src/docs.blood`, `src/swagger_theme.blood`, `src/llms.blood`) transform contracts and configs into JSON/HTML/text without touching `http.App`.
  - *Standalone `http.App` layers* (`Cors`, `RequestLog`, `ErrorFormat`, `Validation422`) work independently via `provide { ... }` even without `FastApi`.
  - *Thin facade* (`FastApi` + `bloodyfast.App`) embeds grouped configs (`OpenApiConfig`, `DocsConfig`) and pre-renders docs once at startup into a single flat handler layer (`RequestLog` stays opt-in so apps only pay for `Clock`/`Log` effects when wanted).
- **Native performance with `io_uring` & `SO_REUSEPORT`** — On Linux, `pkg/http` runs single-process `io_uring` reactors (`WORKERS=1`) or `SO_REUSEPORT` sharded reactors across physical cores (`WORKERS=6` via `bloodyfast.serve` / `ServeConfig`), keeping release binaries around `1.13 MiB` and RSS in single-digit MiB.
- **Fail-closed defaults** — `ErrorFormat(.Redact)` strips `5xx` internal details, `Cors` defaults `allow_origins` to `[]` and rejects `"*"` with credentials, `RequestLog` omits query strings and request headers, `secure_eq` provides constant-time comparison, and `html.escape_*` sanitizes every embedded doc string/JSON value.

## Benchmarks

Parity-verified CRUD comparison (`bench/crud/`) running the same API surface — CRUD routes, Bearer auth (`401`), multi-field validation (`422`), CORS preflight, and OpenAPI `3.1.0` — against **Axum** (`0.8`, Tokio `rt-multi-thread`, `utoipa`) and **FastAPI** (`0.169.1`, single-worker `uvicorn`, Pydantic `2.14.4`).

<img src="docs/assets/bench-overview.png" alt="BloodyFast vs Axum vs FastAPI benchmark overview — 705K peak RPS, 2.18x faster OpenAPI than Axum, 232x faster PUT than FastAPI, 6.1 MiB RSS" width="100%">

<img src="docs/assets/bench-scenarios.png" alt="BloodyFast 10-scenario CRUD benchmark suite throughput matrix vs Axum and FastAPI" width="100%">

<img src="docs/assets/bench-footprint.png" alt="BloodyFast latency, RSS memory, and release binary size comparison vs Axum and FastAPI" width="100%">

### Headline Numbers (10-Scenario Suite)

| Metric | `bloodyfast` (`6w`) | `bloodyfast` (`1w`) | `axum` (Tokio mt) | `fastapi` (`uvicorn` 1w) |
| --- | ---: | ---: | ---: | ---: |
| `01_health` (`GET /health`, `c=64`) | **693,590 RPS** (`0.077 ms` p50) | 194,359 RPS | 383,863 RPS (`0.152 ms`) | 4,195 RPS (`15.1 ms`) |
| `02_get_item` (`GET /items/1`, `c=64`) | **673,894 RPS** (`0.083 ms` p50) | 181,876 RPS | 380,672 RPS (`0.154 ms`) | 3,909 RPS (`16.1 ms`) |
| `07_write_put_200` (`PUT /items/1`, `c=64`) | **632,865 RPS** (`0.088 ms` p50) | 177,225 RPS | 342,633 RPS (`0.170 ms`) | 2,727 RPS (`23.3 ms`) |
| `09_openapi_json` (`GET /openapi.json`, `c=64`) | **608,974 RPS** (`0.090 ms` p50) | 177,703 RPS | 278,742 RPS (`0.215 ms`) | 7,108 RPS (`8.9 ms`) |
| `10_high_conc_256` (`GET /items/1`, `c=256`) | **705,262 RPS** (`0.301 ms` p50) | 186,588 RPS | 466,831 RPS (`0.499 ms`) | 3,801 RPS (`66.7 ms`) |
| `GET /docs` (10s official run) | **518,045 RPS** (`0.108 ms` p50) | — | — | — |
| Final RSS (after `c=256`) | **6.1 MiB** | **4.6 MiB** | 14.0 MiB | 56.7 MiB |
| Release binary size | **1.13 MiB**\* | **1.13 MiB**\* | 13.75 MiB\* | Python + `.venv` |

\* `axum` embeds Swagger UI assets via `utoipa-swagger-ui`; `bloodyfast` and `fastapi` serve HTML referencing Swagger UI CDN URLs.

- **Environment:** AMD Ryzen 5 5600X (6C / 12T), 15 GiB RAM, Linux `7.3.9`, Blood `0.0.25` (`--release`), Rust `1.100.1` (`--release`), Python `3.13.16`, `bench/crud/loadgen.go` (HTTP/1.1 keep-alive, `2s` warmup / `5s` measure, `40/40` runs `fail=0`, `verify.py` `PASS`).
- **Trade-off note:** At `c=256` on a single host sharing CPU with `loadgen`, `bloodyfast (6w)` leads throughput (`1.51×`) and `p50` (`0.301` vs `0.499 ms`), while Tokio work-stealing produces a tighter `p99` (`1.440` vs `1.613 ms`).
- **Full data & analysis:** [`bench/crud/SUITE_RESULTS.md`](bench/crud/SUITE_RESULTS.md), [`bench/crud/RESULTS.md`](bench/crud/RESULTS.md), and raw [`bench/crud/suite_results.csv`](bench/crud/suite_results.csv).

## Swagger UI (`/docs`)

<img src="docs/assets/swagger-ui.png" alt="BloodyFast Swagger UI — /docs dark crimson theme" width="100%">

## In code

### First steps — Hello API

<img src="docs/assets/code-hello-api.png" alt="BloodyFast Hello API example — Zero to OpenAPI 3.1" width="100%">

Typed routes, Swagger UI (`/docs`), and ReDoc (`/redoc`) from [`examples/hello_api.blood`](examples/hello_api.blood).

### Routes as contracts

<img src="docs/assets/code-contracts.png" alt="BloodyFast typed contracts example — ItemFilter, ItemError, and ItemsApi" width="100%">

Query structs, headers, explicit `201` statuses, and domain errors in [`benchmarks/reference_api.blood`](benchmarks/reference_api.blood).

### Structured 422 validation

<img src="docs/assets/code-validation.png" alt="BloodyFast 422 validation example — RFC 9457 ProblemDetails with multi-field errors" width="100%">

Multi-field `Validator` and `Validation422` normalization layer in [`src/validation.blood`](src/validation.blood) and [`src/validation_layer.blood`](src/validation_layer.blood).

### Zero-socket loopback tests

<img src="docs/assets/code-tests.png" alt="BloodyFast zero-socket loopback test example using provide and http.call_req" width="100%">

In-memory route testing via `provide` and `http.call_req` in [`benchmarks/tasks_tests.blood`](benchmarks/tasks_tests.blood).

## Install

Requires Blood `v0.0.25`.

```sh
blood pkg add github:ashfromsky/bloodyfast@v0.1.0
```

Blood ignores `grants` inside fetched packages, so add explicit capability grants in your standalone `package.blood` (or `workspace.blood` in a workspace):

```blood
Package {
    name: "my_api"
    entry: "my_api.main"
    toolchain: "0.0.25"
    deps: [
        Dep { name: "bloodyfast", source: .Git { url: "https://github.com/ashfromsky/bloodyfast.git", tag: "v0.1.0" }, caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler] }
    ]
    grants: [
        Grant { via: ["bloodyfast", "http"], caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
        Grant { via: ["bloodyfast", "http", "schedule"], caps: [.Clock] }
        Grant { via: ["bloodyfast", "http", "tls"], caps: [.Fs] }
        Grant { via: ["bloodyfast", "http", "tls.io"], caps: [.Fs, .Net] }
    ]
}
```

If your app also uses `http` directly (`@derive(http.Api)`, `http.CorsConfig`, `http.serve`), add `Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }` and drop the `Grant { via: ["bloodyfast", "http"], ... }` line (root the remaining `schedule`/`tls`/`tls.io` grants at `["http", ...]`, since a direct `Dep` cannot also have a `Grant`). Then run `blood pkg lock`.

## Quickstart

From [`examples/hello_api.blood`](examples/hello_api.blood):

```blood
/// Minimal FastAPI-style app in Blood (comparable to FastAPI "First Steps").
namespace hello_api

@derive(std.Json, std.JsonSchema, Eq, Show)
pub struct Message {
    pub message: str,
}

@derive(std.Json, std.JsonSchema, Eq, Show)
pub struct ItemResponse {
    pub item_id: u64,
    pub q: Option<str> = .None,
}

@derive(http.Api)
pub service ItemsApi {
    /// Root greeting endpoint.
    @http.get(path: "/", public: true)
    fn root() -> Message

    /// Fetch an item by numeric ID with optional query parameter `q`.
    @http.get(path: "/items/{item_id}", public: true)
    @http.query_params(q)
    fn read_item(item_id: u64, q: Option<str>) -> ItemResponse
}

pub layer ItemsApiLive: ItemsApi {
    fn root() -> Message {
        Message { message: "Hello World" }
    }

    fn read_item(item_id: u64, q: Option<str>) -> ItemResponse {
        let q_owned: Option<str> = match q {
            .Some(s) => .Some(s.clone()),
            .None => .None,
        }
        ItemResponse { item_id, q: q_owned }
    }
}

pub fn build_app() -> bloodyfast.BuiltDocs {
    bloodyfast.FastApi {
        openapi: bloodyfast.OpenApiConfig {
            title: "BloodyFast Hello API",
            version: "0.1.0",
            description: "FastAPI-style app serving OpenAPI 3.1, Swagger UI (/docs), and ReDoc (/redoc).",
        },
        docs: bloodyfast.DocsConfig { docs_ui: .Swagger },
    }
        .include_router(ItemsApi.Http.contract())
        .with_schema<Message>("Message")
        .with_schema<ItemResponse>("ItemResponse")
        .with_cors(http.CorsConfig { allow_origins: ["*"] })
        .with_error_format(.Redact)
        .with_validation_422()
        .with_health("/health")
        .build()
}

pub fn main() fails { std.sys.IoError, http.RouteConflict } {
    provide { std.sys.Host } {
        let app = build_app()
        provide { ItemsApiLive, ItemsApi.Http.App } {
            provide { bloodyfast.App(move app) } {
                std.sys.Stdio.write_out("Listening on http://127.0.0.1:8000 (docs: /docs, redoc: /redoc, schema: /openapi.json)\n")?
                http.serve(8000u16)?
            }
        }
    }
}
```

## Commands

Requires Blood `v0.0.25`.

```sh
blood pkg fetch
./scripts/check.sh          # blood --version, check, lint, and test
./scripts/bench.sh          # deterministic FNV-1a benchmark gate (benchmarks/sums.tsv)
./scripts/smoke-consumer.sh # verify external consumer package dependency install
blood run hello_api.main    # start example server on :8000
```

Once running, open `http://127.0.0.1:8000/docs`, `http://127.0.0.1:8000/redoc`, or `http://127.0.0.1:8000/openapi.json`.

To run the cross-framework CRUD suite against Axum and FastAPI (requires Go, Rust/Cargo, Python 3.13 + `uv`):

```sh
./bench/crud/run_suite.sh
```

## Alpha Limitations & Known Quirks

- **Blood `v0.0.25` pinned:** `package.lock` and `toolchain: "0.0.25"` target Blood `v0.0.25`; newer compiler versions are untested.
- **Per-request doc clone:** `pkg/http` `v0.0.25` `http.Body.Text(str)` accepts owned `str` only, so pre-rendered `/openapi.json`, `/docs`, and `/redoc` strings are cloned on each request.
- **CDN assets by default:** Swagger UI, ReDoc, and Scalar load from jsDelivr unless you override `swagger_js_url`, `swagger_css_url`, `redoc_js_url`, or `scalar_js_url` (and set `*_with_google_fonts: false` for offline use).
- **`@http.mount` prefixes:** Mounted child `ApiContract.path` values are not rewritten automatically — use `include_router_with_prefix` / `prefix_contract` when registering mounted routers.
- **`fails { E }` error detail:** On Blood `v0.0.25`, `@derive(http.Api)` dispatches only `http.Status` for `fails { E }` (omitting custom `detail`). Use `HttpError` constructors in `src/responses.blood` when custom problem details are required.
- **`DELETE` OpenAPI status:** Returning `()` from `@http.delete` yields `204` at runtime, while OpenAPI emits `200` unless you annotate `status: 204`.
- **Schema limitations:** Automatic JSON Schema emission for `where` refinement bounds and recursive `std.JsonSchema` derives are not yet supported; register custom schemas via `.with_raw_schema(...)`.
- **Out of MVP scope:** OAuth2/OIDC flows, multipart file uploads, streaming responses, and WebSockets are deferred.

## Roadmap

Path from `v0.1.0` (early alpha on Blood `v0.0.25`) to production-ready `v1.0.0`, ordered by dependency:

<img src="docs/assets/roadmap.png" alt="BloodyFast roadmap from v0.1.0 alpha through v0.2.0, v0.3.0, v0.4.0, v0.5.0 to v1.0.0" width="100%">

## Documentation & Community

- [`docs/fastapi-parity.md`](docs/fastapi-parity.md) — feature parity matrix & roadmap
- [`benchmarks/TASKS.md`](benchmarks/TASKS.md) & [`benchmarks/README.md`](benchmarks/README.md) — acceptance tasks & CI benchmark gate
- [`bench/crud/SUITE_RESULTS.md`](bench/crud/SUITE_RESULTS.md) & [`bench/crud/RESULTS.md`](bench/crud/RESULTS.md) — benchmark methodology & raw comparisons
- [`examples/README.md`](examples/README.md) — runnable examples
- [`CONTRIBUTING.md`](CONTRIBUTING.md) · [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md) · [`SECURITY.md`](SECURITY.md) · [`SUPPORT.md`](SUPPORT.md) · [`CHANGELOG.md`](CHANGELOG.md)

## For Coding Agents

Give Claude Code, OpenCode, Codex, or any coding agent this repo skill before asking it to build or test `bloodyfast` services:

```text
Read skills/bloodyfast/SKILL.md (and .agents/skills/blood/SKILL.md for Blood syntax) before writing or modifying any bloodyfast code or tests.
```

## Brand assets

- `docs/assets/banner.png` — README hero banner (`1280×480`)
- `docs/assets/bench-overview.png` — benchmark overview hero banner (`1280×640`)
- `docs/assets/bench-scenarios.png` — 10-scenario throughput matrix banner (`1280×720`)
- `docs/assets/bench-footprint.png` — latency, RSS, and binary footprint banner (`1280×560`)
- `docs/assets/roadmap.png` — release roadmap banner `v0.1.0` to `v1.0.0` (`1280×1504`)
- `docs/assets/swagger-ui.png` — BloodyFast Swagger UI `/docs` design (`1440×1280`)
- `docs/assets/code-hello-api.png` — Hello API showcase (`1280×560`)
- `docs/assets/code-contracts.png` — Typed contracts showcase (`1280×560`)
- `docs/assets/code-validation.png` — Validation 422 dual showcase (`1280×560`)
- `docs/assets/code-tests.png` — Zero-socket loopback tests showcase (`1280×560`)
- `docs/assets/logo.svg` — flat crimson horizontal lockup (outlined vector)
- `docs/assets/logo-mark.svg` — standalone droplet-bolt icon mark

## License

[MIT](LICENSE) © 2026 Tymofii Viktorovych Shchur
