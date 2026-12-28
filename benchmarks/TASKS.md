# Test Tasks & Acceptance Scenarios

Acceptance tasks track expected `bloodyfast` behavior across every implemented and planned FastAPI-parity feature. Completed tasks are executable in [tasks_tests.blood](tasks_tests.blood) and exercised by `blood test` in CI.

## Active (Executed on Every `blood test` / CI Run)

| ID | Task | Verifies | Benchmark |
| --- | --- | --- | --- |
| T01 | Multi-router CRUD & typed extractors | `@http.mount`, path/query-struct/header/`Vec` query params, JSON body, `http.With` `201`, `fails` -> `404` | `bench_app_crud_roundtrip` |
| T02 | OpenAPI 3.1 contract generation & overrides | `info`, `servers`, `tags`, multi-router `paths`, `components.schemas`, `ProblemDetails`, `prefix_contract` / `include_router_with_prefix`, `OperationMeta` (`tags`, `summary`, `description`, `deprecated`, `response_type`, `extra_responses`, per-op `security`), `with_health_openapi` | `bench_openapi_build`, `bench_openapi_meta` |
| T03 | Docs endpoints & HTTP semantics | `GET /openapi.json`, `GET /docs`, `GET /redoc`, `POST /docs` -> `405`, unknown route -> `404` | `bench_app_docs_routes` |
| T04 | Alternate docs UI & XSS escaping | Scalar HTML, `init_oauth`/`title`/`openapi_url` escaping in Swagger UI | `bench_docs_swagger_html`, `bench_docs_redoc_and_scalar_html` |
| T05 | Deterministic benchmark oracle | Repeated OpenAPI builds emit identical JSON and non-zero FNV-1a digest | `bench_openapi_build` |
| T06 | Structured `422` validation errors | RFC 9457 `ProblemDetails` with per-field `errors[]` (`loc`, `msg`, `type`) on invalid body/params + `Validation422` layer + OpenAPI `422` `ValidationProblem` `$ref` | `bench_validation_422` |
| T07 | Error normalization & `5xx` redaction | `http.ProblemPolicy.Redact` omits `detail` on `5xx`, `.IncludeDetails` preserves it, `404`/`405` normalized to `application/problem+json` preserving `Allow` | `bench_error_format` |
| T08 | CORS middleware layer | Preflight `OPTIONS`, explicit allowed origins, denied origin omits `Access-Control-Allow-Origin`, credentials, `Vary: Origin`, headers attached on `4xx`/`5xx` | `bench_cors_middleware` |
| T09 | Structured request logging layer | Records `method`, `path`, `status`, and monotonic `duration_ns` (`Info`/`Warn`/`Error`) without leaking query strings or `Authorization` headers | `tasks_tests.blood` (no `bench_*`: `blood bench` forbids `needs`, Law S1 rejects `Clock` layer) |
| T10 | Auth extractors, guards (`BearerAuth` / `ApiKeyAuth`) & OpenAPI `securitySchemes` | Valid Bearer/API key succeed; missing/invalid return `401` `ProblemDetails` (`WWW-Authenticate: Bearer` on Bearer); `AuthPolicy.from_contract` bypasses `public: true` (and `HEAD` on public `GET`); `components.securitySchemes` emitted | `bench_security_auth`, `bench_security_guards` |
| T13 | Agent digest (`GET /llms.txt`) & `verify_contract` | Opt-in `/llms.txt` serves compact `text/plain` digest from `ApiDoc`; `verify_contract` verifies OpenAPI `3.1.0` ops, `405` on `POST /openapi.json`, and `401` on unauthenticated static protected `GET` routes | `bench_llms_and_contract` |
| T14 | Redirects, `HttpError` constructors & `TestClient` extensions | `redirect`/`303`/`308` with CR/LF guard, `HttpError` (`Status`/`Problem`/`IntoResponse`), `bad_request`/`not_found`/`conflict`/`too_many_requests`/`internal_error`, `TestClient` `.head`/`.post_bytes`/`.post_form`/`.with_cookie`/`.with_api_key`, `TestResponse` `.assert_header`/`.assert_json` | `bench_responses_and_testclient` |

## Backlog (Add Test Task + Benchmark When Implementing Feature)

Aligned with [docs/fastapi-parity.md](../docs/fastapi-parity.md):

| ID | Feature | Required Acceptance Criteria |
| --- | --- | --- |
| T11 | Pagination query extractors | Bounded `PageParams` / `CursorParams` with defaults, rejection of out-of-range values, and OpenAPI schema emission |
| T12 | Request ID propagation middleware | Generates/echoes `X-Request-ID` header and includes request ID in `RequestLog` events without leaking secrets |

## Maintenance Rule

When implementing any new feature or changing existing behavior:
1. Move or add its task in this file with concrete acceptance criteria.
2. Add executable assertions in [tasks_tests.blood](tasks_tests.blood).
3. Update [reference_api.blood](reference_api.blood) (canonical usage example) and add or extend a `pub fn bench_*` in [app_bench.blood](app_bench.blood).
4. Refresh [sums.tsv](sums.tsv) only when output changes intentionally, and verify with `./scripts/check.sh && ./scripts/bench.sh`.
