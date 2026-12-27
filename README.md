# bloodyfast

Experimental alpha web framework inspired by [FastAPI](https://fastapi.tiangolo.com/), extending its ideas onto the [Blood](https://github.com/anomalyco/blood) language (`v0.0.25`) as a thin layer over `pkg/http`.

## Goal

Fast, reliable agentic backend development on a specialized language:

- Fast incremental `blood check`
- Strict typing with explicit `needs`/`fails`/`provide` effects
- Zero-socket in-memory HTTP tests via `http.Call.Loopback`
- Automatic OpenAPI `3.1.0`, `/docs`, and `/redoc` generation

## Status

> **Early alpha.** Both Blood (`v0.0.25`) and `bloodyfast` are under active development. APIs will change. Do not use in production.

## Quick Example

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
        title: "BloodyFast Hello API",
        version: "0.1.0",
        description: "FastAPI-style app serving OpenAPI 3.1, Swagger UI (/docs), and ReDoc (/redoc).",
        docs_ui: .Swagger,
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
blood check
blood test
blood run hello_api.main
```

Once running, open `http://127.0.0.1:8000/docs`, `http://127.0.0.1:8000/redoc`, or `http://127.0.0.1:8000/openapi.json`.

## What Works Today

- OpenAPI `3.1.0` document generation at `/openapi.json` with `components.schemas` and `$ref`
- Swagger UI at `/docs` (default)
- Scalar API Reference option (`docs_ui: .Scalar`)
- ReDoc at `/redoc`
- Zero-socket in-memory HTTP tests (`http.Call.Loopback`, `http.call`, `http.TestReq`)

See [`docs/fastapi-parity.md`](docs/fastapi-parity.md) for current coverage and roadmap.
