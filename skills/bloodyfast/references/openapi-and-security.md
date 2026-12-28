# OpenAPI 3.1, Docs UI, and Security

All `bloodyfast` symbols match `src/openapi/*.blood`, `src/docs.blood`, `src/swagger_theme.blood`, and `src/app.blood` on `main`.

## `SchemaRegistry` & Type Resolution

`SchemaRegistry` maps Blood type names emitted by `@derive(http.Api)` to `std.json.Value` schemas for `components.schemas`.

- **Methods:** `SchemaRegistry.new()`, `.register<T: std.JsonSchema>(mut r, name)`, `.register_schema(mut r, name, move schema)`, `.with<T>(move r, name)`, `.with_schema(move r, name, move schema)`, `.has(r, name) -> bool`, `.lookup(r, name) -> Option<std.json.Value>`, `.len(r) -> u64`.
- **Re-registration:** Registering an existing `name` replaces its schema in place.
- **Built-in resolution (`resolve_type_schema`):** `bool`, `str`, `f32`/`f64`, `u8`–`u64`, `i8`–`i64`, `[u8]`/`Vec<u8>` (`format: "binary"`), `With<T>`, `Option<T>` / `std.FieldPatch<T>` (`anyOf: [T, {"type":"null"}]`), `Vec<T>`, `Set<T>` / `std.Set<T>` (`uniqueItems: true`), `Map<K, V>` / `std.Map<K, V>` / `SecureMap<K, V>` / `std.SecureMap<K, V>` / `OrderedMap<K, V>` / `std.OrderedMap<K, V>` (`additionalProperties`), and registered names as `{"$ref":"#/components/schemas/..."}` (escaping `~` -> `~0`, `/` -> `~1`).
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
    .with_bearer_auth("BearerAuth")
    .with_api_key_auth("ApiKeyAuth", "X-API-Key")

let json_str: str = doc.to_json()
let json_val: std.json.Value = doc.to_value()
```

- When `include_problem_response: true` (default), operations with inputs emit `responses["422"]` -> `$ref: "#/components/schemas/ValidationProblem"` (auto-adding `ValidationError` and `ValidationProblem` to `components.schemas`), and operations with `fails { ... }` emit `responses["default"]` -> `$ref: "#/components/schemas/ProblemDetails"`.
- **Mounted routers & prefixes:** `@http.mount(path: "/items")` does not rewrite child `ApiContract.path` automatically; use `bloodyfast.prefix_contract("/items", Child.Http.contract())` (also reusable for `AuthPolicy.from_contract(...)`), `FastApi.include_router_with_prefix("/items", ...)`, or `ApiDoc.with_contract_prefix("/items", ...)`.
- **Per-operation overrides:** Use `.with_operation_meta(op, OperationMeta { ... })` or `.with_route_meta(method, path, OperationMeta { ... })` on `FastApi`/`ApiDoc` to override `tags`, `summary`, `description`, `deprecated`, `response_type` (restores JSON schema for handlers returning `http.Response`), `extra_responses` (`ExtraResponse` — overrides matching `2xx`/`401`/`422` without duplicate keys), and per-op `security` (`.Some([])` clears global security for that operation).
- **Documenting `/health`:** `FastApi.with_health_openapi()` adds `GET <health_url>` (public, `HealthStatus` schema) to OpenAPI without changing default output when disabled.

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

## Security & Authentication (`src/security.blood`)

`FastApi` and `ApiDoc` both expose `.with_security_scheme(name, move scheme)`, `.with_bearer_auth(name)`, and `.with_api_key_auth(name, header_name)` backed by `OpenApiConfig.security_schemes`. Registered schemes are emitted under `components.securitySchemes`, and op-level `security` plus `401` (`$ref: "#/components/schemas/ProblemDetails"`) are added to every operation where `EndpointContract.is_public` is `false`.

- **Types:** `ApiKeyIn` (`.Header`, `.Query`, `.Cookie`), `SecurityScheme` (`.HttpBearer { bearer_format, description }`, `.ApiKey { name, location, description }`), `NamedSecurityScheme { name, scheme }`.
- **Extractors, comparison & error helpers:**
  - `bloodyfast.extract_bearer(req: http.Request) -> Option<str>` (delegates to `http.Request.bearer` / `http.bearer_token`: ASCII case-insensitive `Bearer `, rejects empty tokens, whitespace, control bytes, DEL, and non-ASCII bytes)
  - `bloodyfast.unauthorized_bearer(detail: str) -> http.Response` (`401` RFC 9457 `ProblemDetails` with `WWW-Authenticate: Bearer`)
  - `bloodyfast.extract_api_key(req: http.Request, name: str, location: ApiKeyIn) -> Option<str>` (`.Header` via `http.api_key_header`, `.Query` via `http.parse_query_pairs`, `.Cookie` via `http.cookie_str_opt`; rejects empty/whitespace-only values)
  - `bloodyfast.unauthorized_api_key(detail: str) -> http.Response` (`401` RFC 9457 `ProblemDetails`)
  - `bloodyfast.forbidden(detail: str) -> http.Response` (`403` RFC 9457 `ProblemDetails`)
  - `bloodyfast.secure_eq(a: str, b: str) -> bool` (constant-time byte comparison via `std.crypto.ct_eq`)
- **Guard layers (`AuthPolicy` + `BearerAuth` / `ApiKeyAuth`):**
  - `AuthPolicy.protect_all()`, `AuthPolicy.from_contract(contract)`, `AuthPolicy.from_contracts(contracts)`, `.allow_public(method, pattern)`, `.is_public_request(req)` — fail-closed (every matched `200` route is protected unless listed as public; `HEAD` inherits public `GET`; unmatched `404`/`405` pass through unchanged).
  - `bloodyfast.BearerAuth(expected_token, policy)` and `bloodyfast.ApiKeyAuth(name, location, expected_key, policy)` — place **inside** `bloodyfast.App(move docs)` so `/openapi.json`, `/docs`, `/redoc`, and `/health` stay served without needing manual `allow_public` entries (for custom DB/multi-key checks, build a custom `http.App` layer using `policy.is_public_request(req)` + `extract_*` + `secure_eq` + `unauthorized_*`/`forbidden`).

### Marking Public Routes

`@http.get(path: "/", public: true)` (or `post`/`put`/`patch`/`delete`) sets `EndpointContract.is_public = true` in `pkg/http`, suppressing op-level `security` and `401` in OpenAPI.

### Custom Credential Verification

For custom verifiers (e.g. multiple tokens, database lookup, or `403` role checks), enforce credentials in a Rung 2 `http.App` layer or handler receiving `@http.request(req)` using `bloodyfast`'s helpers (native `http.Request.bearer`, `http.bearer_token`, `http.api_key_header`, and `http.request_header` remain usable directly underneath):

```blood
priv fn require_bearer(req: http.Request) -> Result<str, http.Response> {
    match bloodyfast.extract_bearer(req) {
        .Some(tok) => .Ok(tok),
        .None => .Err(bloodyfast.unauthorized_bearer("Not authenticated")),
    }
}

priv fn require_api_key(req: http.Request, header_name: str) -> Result<str, http.Response> {
    match bloodyfast.extract_api_key(req, header_name, .Header) {
        .Some(key) => .Ok(key),
        .None => .Err(bloodyfast.unauthorized_api_key("Missing API key")),
    }
}
```
