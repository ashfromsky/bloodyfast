# OpenAPI 3.1, Docs UI, and Security

All `bloodyfast` symbols match `src/openapi/*.blood`, `src/docs.blood`, `src/swagger_theme.blood`, and `src/app.blood` on `main`.

## `SchemaRegistry` & Type Resolution

`SchemaRegistry` maps Blood type names emitted by `@derive(http.Api)` to `std.json.Value` schemas for `components.schemas`.

- **Methods:** `SchemaRegistry.new()`, `.register<T: std.JsonSchema>(mut r, name)`, `.register_schema(mut r, name, move schema)`, `.with<T>(move r, name)`, `.with_schema(move r, name, move schema)`, `.has(r, name) -> bool`, `.lookup(r, name) -> Option<std.json.Value>`, `.len(r) -> u64`.
- **Re-registration:** Registering an existing `name` replaces its schema in place.
- **Built-in resolution (`resolve_type_schema`):** `bool`, `str`, `f32`/`f64`, `u8`–`u64`, `i8`–`i64`, `[u8]`/`Vec<u8>` (`format: "binary"`), `With<T>`, `Option<T>` (`anyOf: [T, {"type":"null"}]`), `Vec<T>`, `Map<K, V>`/`std.Map<K, V>` (`additionalProperties`), and registered names as `{"$ref":"#/components/schemas/..."}` (escaping `~` -> `~0`, `/` -> `~1`).
- **Query-struct expansion:** Optional (`!p.required`) `@http.query_struct` parameters expand their registered schema's `properties` into individual query parameters.

Register schemas via `FastApi.with_schema<T>("Name")` / `.with_raw_schema("Name", move schema)` or directly on `ApiDoc`.

## `OpenApiConfig` & `ApiDoc`

```blood
let doc = bloodyfast.ApiDoc.new(bloodyfast.OpenApiConfig {
    title: "Items Service",
    version: "0.1.0",
    description: "Service summary",
    servers: [bloodyfast.OpenApiServer { url: "https://api.example.com", description: "Prod" }],
    tags: [bloodyfast.OpenApiTag { name: "ItemsApi", description: "Item operations" }],
    include_problem_response: true,
})
    .with_contract(ItemsApi.Http.contract())
    .with_schema<Item>("Item")
    .with_schema<ItemFilter>("ItemFilter")

let json_str: str = doc.to_json()
let json_val: std.json.Value = doc.to_value()
```

- When `include_problem_response: true` (default), operations with inputs emit `responses["422"]` -> `$ref: "#/components/schemas/ValidationProblem"` (auto-adding `ValidationError` and `ValidationProblem` to `components.schemas`), and operations with `fails { ... }` emit `responses["default"]` -> `$ref: "#/components/schemas/ProblemDetails"`.
- **Mounted routers:** `@http.mount(path: "/items")` does not rewrite child `ApiContract.path` automatically; prefix child contracts before `.include_router(...)` (see `prefix_contract` in `benchmarks/reference_api.blood`).

## `/openapi.json`, `/docs` (Swagger UI / Scalar), and `/redoc`

`FastApi` serves pre-rendered OpenAPI JSON and HTML docs via `bloodyfast.App(move docs)`:

| Setting | Default | Behavior |
| --- | --- | --- |
| `FastApi.openapi_url` | `.Some("/openapi.json")` | `.None` or `.Some("")` disables `/openapi.json`, `/docs`, and `/redoc` together |
| `DocsConfig.docs_url` | `.Some("/docs")` | `.None` or `.Some("")` disables docs UI while keeping `/openapi.json` |
| `DocsConfig.redoc_url` | `.Some("/redoc")` | `.None` or `.Some("")` disables ReDoc |
| `DocsConfig.docs_ui` | `.Swagger` | `.Swagger` (Swagger UI) or `.Scalar` (Scalar API Reference) |
| `DocsConfig.swagger_theme` | `.BloodyFast` | `.BloodyFast` (dark crimson theme) or `.Default` (plain Swagger UI) |
| `DocsConfig.swagger_with_google_fonts` | `true` | Set `false` to drop Google Fonts `<link>` tags |
| `DocsConfig.swagger_ui_parameters` | `.None` | Merged over `swagger_ui_default_parameters()` |
| `DocsConfig.swagger_ui_init_oauth` | `.None` | Emits escaped `ui.initOAuth(...)` call |
| `DocsConfig.redoc_with_google_fonts` | `true` | Set `false` for offline/custom ReDoc |
| Asset URLs | `DEFAULT_SWAGGER_JS_URL`, `DEFAULT_SWAGGER_CSS_URL`, `DEFAULT_REDOC_JS_URL`, `DEFAULT_SCALAR_JS_URL`, `DEFAULT_DOCS_FAVICON_URL` | Override for self-hosted assets |

Standalone pure generators in `src/docs.blood`: `swagger_ui_html(SwaggerUiConfig)`, `redoc_html(RedocConfig)`, `scalar_html(ScalarConfig)`, `swagger_ui_default_parameters()`, and `html_safe_json(value)` (escapes `<`, `>`, `&`, `U+2028`, `U+2029` via `html.escape_js_value`).

## Security & Authentication on `main`

> **Unmerged branch note:** `SecurityScheme`, `FastApi.with_bearer_auth`, `FastApi.with_api_key_auth`, `extract_bearer`, and `extract_api_key` do **not** exist on `main` (they live on unmerged branch `feat/security-schemes`). Do not reference them in code targeting `main`.

### Marking Public Routes

`@http.get(path: "/", public: true)` (or `post`/`put`/`patch`/`delete`) sets `EndpointContract.is_public = true` in `pkg/http`.

### Extracting Bearer / API Key Credentials (Native `pkg/http`)

Use `pkg/http`'s real helpers directly in Rung 2 `http.App` layers or handlers receiving `@http.request(req)`:

- `http.Request.bearer(req) -> Option<str>` (delegates to `http.bearer_token`)
- `http.bearer_token(req: http.WireRequest, rx: [u8]) -> Option<str>` — matches `Bearer ` ASCII case-insensitively; rejects empty tokens, whitespace, control bytes, DEL, and non-ASCII bytes
- `http.api_key_header(req: http.WireRequest, rx: [u8], header_name: str) -> Option<str>` — OWS-trimmed non-empty header value
- `http.request_header(req: http.WireRequest, rx: [u8], name: str) -> Option<str>`

Returning `401 Unauthorized` with RFC 9457 Problem Details and `WWW-Authenticate`:

```blood
priv fn require_bearer(req: http.Request) -> Result<str, http.Response> {
    match req.bearer() {
        .Some(tok) => .Ok(tok),
        .None => .Err(
            http.Response.status_problem(401u16)
                .with_added_header("WWW-Authenticate", "Bearer"),
        ),
    }
}

priv fn require_api_key(req: http.Request, header_name: str) -> Result<str, http.Response> {
    match http.api_key_header(req.wire(), req.rx.view_of(), header_name) {
        .Some(key) => .Ok(key),
        .None => .Err(http.Response.status_problem(401u16)),
    }
}
```
