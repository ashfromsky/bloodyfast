# Middleware and Testing

All APIs match `src/app.blood`, `src/cors.blood`, `src/errors.blood`, `src/logging.blood`, `src/testclient.blood`, `src/middleware_tests.blood`, and `src/logging_tests.blood` on `main`.

## Unified Stack (`FastApi` + `bloodyfast.App`)

Configure cross-cutting policies once on `FastApi` and build a single flat `http.App` layer:

```blood
let docs: bloodyfast.BuiltDocs = bloodyfast.FastApi {
    openapi: bloodyfast.OpenApiConfig { title: "My API", version: "0.1.0" },
}
    .include_router(ItemsApi.Http.contract())
    .with_schema<Item>("Item")
    .with_cors(http.CorsConfig {
        allow_origins: ["https://app.example.com"],
        allow_methods: "GET, POST, OPTIONS",
        allow_headers: "Authorization, Content-Type",
        allow_credentials: true,
        max_age_secs: .Some(600u64),
    })
    .with_error_format(.Redact)
    .with_validation_422()
    .with_health("/health")
    .build()
```

Execution order inside `bloodyfast.App(move docs)` (`src/app.blood`):

1. `req.cors_preflight(cfg)` short-circuits `OPTIONS` preflight when `cors` is configured.
2. Built-in `GET` routes (`openapi_url`, `docs_url`, `redoc_url`, `health_url` -> `200 {"status":"ok"}`) when `match_status == 200u16`, otherwise inner `http.App.handle(mut req)` (so `POST /health` falls through to `405`).
3. `normalize_validation_response(move res)` when `res.status >= 400u16` and `validation_422` is `true`.
4. `normalize_error_response(move res, policy)` when `res.status >= 400u16` and `error_policy` is configured.
5. `apply_cors_fast(req, mut res, cfg, docs.wildcard_cors)` when `cors` is configured (so error and normalized responses also carry CORS headers).

Use `bloodyfast.EmptyApp` as the inner `http.App` for docs-only apps or minimal tests without API routes. `RequestLog` is **not** embedded in `FastApi` (because it adds `needs { std.sys.Clock, std.Log }`); compose it explicitly when wanted.

## Standalone Layers

Every middleware works standalone via `provide { ... }` without `FastApi`:

| Layer | `needs` | Behavior |
| --- | --- | --- |
| `bloodyfast.Cors(cfg: http.CorsConfig)` | `http.App` | Preflight + response CORS headers. `allow_origins` defaults to `[]` (fail closed). `"*"` is ignored when `allow_credentials: true` — list explicit origins instead. |
| `bloodyfast.RequestLog` | `http.App`, `std.sys.Clock`, `std.Log` | Emits target `"bloodyfast.http"`, msg `"http_request"`, fields `method`, `path`, `status`, `duration_ns`. Levels: `.Info` (`<400`), `.Warn` (`400..499`), `.Error` (`>=500`). Omits query strings and request headers. |
| `bloodyfast.ErrorFormat(policy: http.ProblemPolicy)` | `http.App` | Rewrites non-JSON `status >= 400` responses into RFC 9457 `application/problem+json` preserving headers (e.g. `Allow` on `405`). Passes through `2xx`/`3xx`, `application/json`, and `application/problem+json`. Use `.Redact` in production (`5xx` omits `detail`); `.IncludeDetails` for dev/tests. |
| `bloodyfast.Validation422` | `http.App` | Normalizes `pkg/http` param/body errors into `422` `ValidationProblem`. |

In a `provide { ... }` list, later layers wrap earlier layers (`src/middleware_tests.blood`):

```blood
provide {
    std.sys.Clock.Test,
    CaptureLog(store),
    ItemsApiLive,
    ItemsApi.Http.App,
    bloodyfast.App(move docs),
    bloodyfast.RequestLog,
    bloodyfast.Cors(cors_cfg),
    bloodyfast.ErrorFormat(.Redact),
} {
    // ErrorFormat wraps Cors wraps RequestLog wraps App wraps ItemsApi.Http.App
}
```

## In-Memory Testing (`TestClient` & `TestResponse`)

`bloodyfast.TestClient` wraps `http.TestReq` and `http.call_req` with zero sockets:

- **Builder:** `TestClient.new()`, `.with_header(name, value)` (replaces prior `name`; clears stored `bearer` if `Authorization`), `.with_bearer(token)` (replaces prior `Authorization`), `.with_api_key(header_name, key)`, `.with_cookie(name, value)` (merges/replaces in `Cookie`).
- **Requests (`needs { http.App }`):** `.get(path)`, `.head(path)`, `.delete(path)`, `.options(path)`, `.post_json<T>(path, body)`, `.put_json<T>(path, body)`, `.patch_json<T>(path, body)`, `.post_bytes(path, body, content_type)`, `.post_form(path, body)`, `.send(move req: http.TestReq)`.
- **`TestResponse`:** `.inner: http.TestRes`, `.status() -> u16`, `.text() -> str`, `.header(name) -> Option<str>`, `.json<T>() -> T fails { std.Malformed, std.json.Bad }`.
- **Chainable assertions:** `.assert_status(expected)`, `.assert_header(name, expected)`, `.assert_contains(substr)`, `.assert_json<T>(expected)`, `.assert_problem(expected_status)`, `.assert_validation_field(field)` (matches a `loc` segment like `"price"` or dotted path like `"body.price"`).

For generated typed clients (`Service.Http.Client`), provide `http.Call.Loopback` instead of calling `TestClient` (`src/bloodyfast_tests.blood`).

## Faking `std.sys.Clock` and `std.Log` in Tests

Match `src/logging_tests.blood` for deterministic duration and log assertions:

```blood
priv struct LogStore {
    priv inner: std.sync.Shared<std.sync.Mutex<Vec<str>>>,
}

priv fn LogStore.new() -> LogStore {
    LogStore { inner: std.sync.Shared.new_mutex<Vec<str>>([]) }
}

priv fn LogStore.close(move store: LogStore) {
    let LogStore { inner } = move store
    std.sync.Shared.release_mutex<Vec<str>>(move inner)
}

priv layer CaptureLog(store: LogStore): std.Log {
    fn enabled(_level: std.log.Level, _target: str) -> bool { true }

    fn emit(
        _level: std.log.Level,
        _target: str,
        _ctx: Option<std.log.SpanContext>,
        msg: str,
        _fields: [std.log.Field],
    ) {
        let entry: str = msg.clone()
        std.sync.Shared.with_mutex<Vec<str>, ()>(
            store.inner,
            |mut entries: Vec<str>| -> () { entries.push(move entry) },
        )
    }

    fn begin_span(
        _level: std.log.Level,
        _target: str,
        _parent: Option<std.log.SpanContext>,
        _name: str,
        _fields: [std.log.Field],
    ) -> Option<std.log.SpanOpen> { .None }

    fn end_span(move open: std.log.SpanOpen, _status: std.log.SpanStatus, _fields: [std.log.Field]) {
        let _ = std.log.SpanOpen.into_parts(move open)
    }
}

test "request logging with fake Clock and Log" {
    let store = LogStore.new()
    defer store.close()
    provide { std.sys.Clock.Test, CaptureLog(store), ItemsApiLive, ItemsApi.Http.App, bloodyfast.RequestLog } {
        std.sys.Clock.Test.set_step(std.time.Duration { ns: 25_000_000 })
        let _ = bloodyfast.TestClient.new().get("/items/42").assert_status(200u16)
    }
}
```
