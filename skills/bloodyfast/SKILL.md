---
name: bloodyfast
description: Build, configure, document, and test FastAPI-style HTTP backends on `bloodyfast` (Blood `v0.0.25`). Use when writing or editing services on `@derive(http.Api)`, `bloodyfast.FastApi`, `bloodyfast.App`, `Validation422`, `Validator`, `ApiDoc`, `SchemaRegistry`, `DocsConfig`, `Cors`, `RequestLog`, `ErrorFormat`, or `bloodyfast.TestClient`.
---

# BloodyFast

FastAPI-style API layer over Blood's `pkg/http`, `std.Json`, `std.JsonSchema`, `where` refinements, and `needs`/`provide`. Early alpha targeting Blood **`v0.0.25`**.

## Hard Rules for Coding Agents

1. **Blood syntax SSOT:** Always load `.agents/skills/blood/SKILL.md` (or run `blood guide [topic]`) before writing or editing `.blood` code. Never guess Blood syntax from Rust, Zig, Swift, Go, or Python.
2. **No invented APIs:** Verify every `bloodyfast` symbol against `src/` and every `http`/`std` signature with `blood show --sig <sym>` or `.reference/blood/`.
3. **In-memory tests only:** Test routes and middleware via `bloodyfast.TestClient` (or `http.call_req` + `http.TestReq`, or `provide { ..., http.Call.Loopback }` for generated `*.Http.Client`). Do not open real sockets in unit tests.
4. **Verify every change:** Run `blood check && blood test` after each change (repo CI gate: `./scripts/check.sh && ./scripts/bench.sh`).
5. **Auth helpers on `main`:** `SecurityScheme`, `NamedSecurityScheme`, `ApiKeyIn`, `AuthPolicy`, `BearerAuth`, `ApiKeyAuth`, `secure_eq`, `forbidden`, `FastApi`/`ApiDoc` `.with_security_scheme`, `.with_bearer_auth`, `.with_api_key_auth`, `extract_bearer`, `unauthorized_bearer`, `extract_api_key`, and `unauthorized_api_key` live in `src/security.blood` and `src/app.blood` (see [openapi-and-security.md](references/openapi-and-security.md)).

## Dependencies (`package.blood` & `workspace.blood`)

For an external app consuming the tagged release:

```sh
blood pkg add github:ashfromsky/bloodyfast@v0.1.0
```

Blood ignores `grants` inside fetched packages. When depending **only** on `bloodyfast`, include all four transitive grants (in `workspace.blood` if using a workspace, otherwise in standalone `package.blood`):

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

When using `http` directly (`@derive(http.Api)`, `http.CorsConfig`, `http.serve`), add `Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }` and root grants at `["http", ...]` instead (a direct `Dep` cannot also have a `Grant`). In this repo's workspace (`examples/package.blood` and `workspace.blood`):

```blood
Package {
    name: "my_api"
    entry: "my_api.main"
    deps: [
        Dep { name: "bloodyfast", source: .Path { path: ".." }, caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler] }
        Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
    ]
}
```

```blood
Workspace {
    toolchain: "0.0.25"
    members: [".", "examples", "benchmarks", "bench/crud/bloodyfast"]
    grants: [
        Grant { via: ["http", "schedule"], caps: [.Clock] }
        Grant { via: ["http", "tls"], caps: [.Fs] }
        Grant { via: ["http", "tls.io"], caps: [.Fs, .Net] }
    ]
}
```

Library `bloodyfast` itself declares `caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler]` and depends on `http` (`.Blood`, `[.Clock, .Fs, .Net, .Process, .Random, .Scheduler]`) and `html` (`.Blood`).

## Minimal Service (Unified Stack)

Derived from `examples/hello_api.blood` (compiled and tested on `main`):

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
                std.sys.Stdio.write_out("Listening on http://127.0.0.1:8000\n")?
                http.serve(8000u16)?
            }
        }
    }
}
```

## Minimal In-Memory Test

From `examples/hello_api_tests.blood`:

```blood
test "hello_api routes and docs" {
    let app = build_app()
    provide { ItemsApiLive, ItemsApi.Http.App } {
        provide { bloodyfast.App(move app) } {
            let client = bloodyfast.TestClient.new()
            let root = client.get("/").assert_status(200u16).assert_contains("Hello World")
            assert root.json<Message>()?.message == "Hello World"
            let _ = client.get("/health").assert_status(200u16)
            let _ = client.get("/openapi.json").assert_status(200u16)
            let _ = client.get("/docs").assert_status(200u16)
            let _ = client.get("/redoc").assert_status(200u16)
            let _ = client.get("/missing").assert_problem(404u16)
            let _ = client.get("/items/not-a-number").assert_problem(422u16).assert_validation_field("path")
        }
    }
}
```

## Public API Map (`namespace bloodyfast`)

| File | Exported Symbols |
| --- | --- |
| `src/bloodyfast.blood` | `VERSION` (`"0.1.0"`) |
| `src/app.blood` | `FastApi` (`include_router_with_prefix`, `with_operation_meta`, `with_route_meta`, `with_health_openapi`, `with_llms_txt`, `with_defaults`), `BuiltDocs` (`duplicate`), `App(move docs)`, `EmptyApp` |
| `src/llms.blood` | `render_llms_txt(doc)` |
| `src/contract.blood` | `ContractReport`, `verify_openapi_contract`, `verify_contract` |
| `src/serve.blood` | `ServeConfig` (`from_env`), `serve`, `serve_single`, `format_bind_url` |
| `src/docs.blood` | `DocsUi` (`.Swagger`, `.Scalar`), `DocsConfig`, `SwaggerUiConfig`, `RedocConfig`, `ScalarConfig`, `swagger_ui_html`, `redoc_html`, `scalar_html`, `swagger_ui_default_parameters`, `html_safe_json`, `DEFAULT_*_URL` |
| `src/swagger_theme.blood` | `SwaggerTheme` (`.BloodyFast`, `.Default`), `BLOODYFAST_SWAGGER_FONTS_URL` |
| `src/openapi/*.blood` | `OpenApiConfig`, `OpenApiServer`, `OpenApiTag`, `ExtraResponse`, `OperationMeta`, `OperationTarget`, `OperationMetaRule`, `prefix_contract`, `ApiDoc` (`with_contract_prefix`, `with_operation_meta`, `with_route_meta`, `with_security_scheme`, `with_bearer_auth`, `with_api_key_auth`), `SchemaRegistry` |
| `src/security.blood` | `ApiKeyIn`, `SecurityScheme`, `NamedSecurityScheme`, `AuthPolicy`, `BearerAuth`, `ApiKeyAuth`, `secure_eq`, `forbidden`, `extract_bearer`, `unauthorized_bearer`, `extract_api_key`, `unauthorized_api_key` |
| `src/validation.blood` | `VALIDATION_STATUS`, `VALIDATION_TITLE`, `ValidationError`, `ValidationProblem`, `Validator` |
| `src/validation_layer.blood` | `Validation422`, `normalize_validation_response` |
| `src/cors.blood` | `Cors(cfg)`, `cors_permissive()` |
| `src/errors.blood` | `ErrorFormat(policy)` |
| `src/logging.blood` | `RequestLog` |
| `src/responses.blood` | `redirect`, `redirect_see_other`, `redirect_permanent`, `HttpError`, `bad_request`, `not_found`, `conflict`, `too_many_requests`, `internal_error` |
| `src/testclient.blood` | `TestClient` (`with_header`, `with_bearer`, `with_api_key`, `with_cookie`, `get`, `head`, `delete`, `options`, `post_json`, `put_json`, `patch_json`, `post_bytes`, `post_form`, `send`), `TestResponse` (`assert_status`, `assert_header`, `assert_contains`, `assert_json`, `assert_problem`, `assert_validation_field`) |

## Where to Read Next

| Task | Read |
| --- | --- |
| CRUD handlers (`GET/POST/PUT/PATCH/DELETE`), status codes, `Validator`, `ValidationProblem`, `Validation422`, `where` refinements | [references/crud-and-validation.md](references/crud-and-validation.md) |
| `SchemaRegistry`, `ApiDoc`, `/openapi.json`, Swagger UI / Scalar / ReDoc, `public: true`, `SecurityScheme`, `extract_bearer` / `extract_api_key`, `401` | [references/openapi-and-security.md](references/openapi-and-security.md) |
| Unified stack vs standalone `Cors` / `RequestLog` / `ErrorFormat` / `Validation422`, `TestClient` / `TestResponse`, fake `Clock` & `Log` in tests | [references/middleware-and-testing.md](references/middleware-and-testing.md) |
| Blood syntax, ownership, effects, diagnostics, traps | `.agents/skills/blood/SKILL.md` and `blood guide` |
