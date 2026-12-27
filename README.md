<div align="center">

<img src="docs/assets/banner.png" alt="BloodyFast — APIs, bled dry." width="100%">

<br>

<img src="docs/assets/logo.svg" alt="BloodyFast" width="220">

**FastAPI, rebuilt in Blood.**

A lightweight FastAPI-style API layer over `pkg/http`, `std.Json`, `std.JsonSchema`, `where` refinements, and `needs`/`provide`.

[Quickstart](#quickstart) · [Examples](examples/README.md) · [Parity matrix](docs/fastapi-parity.md) · [Blood](https://blood-lang.org)

</div>

> [!NOTE]
> Early alpha targeting Blood **`v0.0.25`**. `bloodyfast` uses original [FastAPI](https://fastapi.tiangolo.com/) as a behavioral specification — without porting Python runtime internals. APIs will change. Do not use in production.

## What's included

- **Native `pkg/http` foundation** — routing, path/query/header/cookie/body/form parsing, typed `@derive(http.Api)` contracts, `needs`/`provide` dependency injection, and zero-socket `http.Call.Loopback` tests.
- **OpenAPI `3.1.0` generator** (`src/openapi/`) — `ApiDoc`, `OpenApiConfig`, and `SchemaRegistry` emitting `info`, `servers`, `tags`, `paths`, `parameters` (including query-struct expansion), `requestBody`, and `components.schemas` with `$ref`.
- **Interactive docs out of the box** (`src/docs.blood`, `src/app.blood`):
  - `GET /openapi.json` — pre-rendered OpenAPI `3.1.0` JSON
  - `GET /docs` — **Swagger UI** (default) or **Scalar** (`docs_ui: .Scalar`)
  - `GET /redoc` — **ReDoc**
- **Safe HTML escaping** — embedded JSON/script values escaped through `html.escape_*`.

See [`docs/fastapi-parity.md`](docs/fastapi-parity.md) for current coverage and roadmap (structured RFC 9457 `422` validation errors, auth extractors, CORS/logging middleware).

## Quickstart

From [`examples/hello_api.blood`](examples/hello_api.blood):

```blood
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
./scripts/check.sh
./scripts/bench.sh
blood run hello_api.main
```

Once running, open `http://127.0.0.1:8000/docs`, `http://127.0.0.1:8000/redoc`, or `http://127.0.0.1:8000/openapi.json`.

## Brand assets

- `docs/assets/banner.png` — README hero banner (`1280×480`)
- `docs/assets/logo.svg` — flat crimson horizontal lockup (outlined vector)
- `docs/assets/logo-mark.svg` — standalone droplet-bolt icon mark
