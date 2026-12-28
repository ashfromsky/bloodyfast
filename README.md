<div align="center">

<img src="docs/assets/banner.png" alt="BloodyFast — APIs, bled dry." width="100%">

<br>

<img src="docs/assets/logo.svg" alt="BloodyFast" width="220">

**FastAPI, rebuilt in Blood.**

A lightweight FastAPI-style API layer over `pkg/http`, `std.Json`, `std.JsonSchema`, `where` refinements, and `needs`/`provide`.

[Quickstart](#quickstart) · [Examples](#in-code) · [Parity matrix](docs/fastapi-parity.md) · [Blood](https://blood-lang.org)

</div>

> [!NOTE]
> Early alpha targeting Blood **`v0.0.25`**. `bloodyfast` uses original [FastAPI](https://fastapi.tiangolo.com/) as a behavioral specification — without porting Python runtime internals. APIs will change. Do not use in production.

## What's included

- **Native `pkg/http` foundation** — routing, path/query/header/cookie/body/form parsing, typed `@derive(http.Api)` contracts, `needs`/`provide` dependency injection, and zero-socket `http.Call.Loopback` tests.
- **OpenAPI `3.1.0` generator** (`src/openapi/`) — `ApiDoc`, `OpenApiConfig`, and `SchemaRegistry` emitting `info`, `servers`, `tags`, `paths`, `parameters` (including query-struct expansion), `requestBody`, and `components.schemas` with `$ref`.
- **Interactive docs out of the box** (`src/docs.blood`, `src/swagger_theme.blood`, `src/app.blood`):
  - `GET /openapi.json` — pre-rendered OpenAPI `3.1.0` JSON
  - `GET /docs` — **Swagger UI** with the animated BloodyFast dark-crimson theme (default; opt out with `swagger_theme: .Default`), or **Scalar** (`docs_ui: .Scalar`)
  - `GET /redoc` — **ReDoc**
- **Safe HTML escaping** — embedded JSON/script values escaped through `html.escape_*`.

- **Auth extractors & middleware** (`src/security.blood`, `src/cors.blood`, `src/errors.blood`, `src/logging.blood`) — `SecurityScheme` / `extract_bearer` / `extract_api_key`, `Cors`, RFC 9457 `ErrorFormat` (`Redact` default for `5xx`), and structured `RequestLog`.

See [`docs/fastapi-parity.md`](docs/fastapi-parity.md) for current coverage and roadmap.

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

## Commands

Requires Blood `v0.0.25`.

```sh
./scripts/check.sh
./scripts/bench.sh
blood run hello_api.main
```

Once running, open `http://127.0.0.1:8000/docs`, `http://127.0.0.1:8000/redoc`, or `http://127.0.0.1:8000/openapi.json`.

## For Coding Agents

Give Claude Code, OpenCode, Codex, or any coding agent this repo skill before asking it to build or test `bloodyfast` services:

```text
Read skills/bloodyfast/SKILL.md (and .agents/skills/blood/SKILL.md for Blood syntax) before writing or modifying any bloodyfast code or tests.
```

## Brand assets

- `docs/assets/banner.png` — README hero banner (`1280×480`)
- `docs/assets/swagger-ui.png` — BloodyFast Swagger UI `/docs` design (`1440×1280`)
- `docs/assets/code-hello-api.png` — Hello API showcase (`1280×560`)
- `docs/assets/code-contracts.png` — Typed contracts showcase (`1280×560`)
- `docs/assets/code-validation.png` — Validation 422 dual showcase (`1280×560`)
- `docs/assets/code-tests.png` — Zero-socket loopback tests showcase (`1280×560`)
- `docs/assets/logo.svg` — flat crimson horizontal lockup (outlined vector)
- `docs/assets/logo-mark.svg` — standalone droplet-bolt icon mark
