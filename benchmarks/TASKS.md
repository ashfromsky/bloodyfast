# Test Tasks & Acceptance Scenarios

Acceptance tasks track expected `bloodyfast` behavior across every implemented and planned FastAPI-parity feature. Completed tasks are executable in [tasks_tests.blood](tasks_tests.blood) and exercised by `blood test` in CI.

## Active (Executed on Every `blood test` / CI Run)

| ID | Task | Verifies | Benchmark |
| --- | --- | --- | --- |
| T01 | Multi-router CRUD & typed extractors | `@http.mount`, path/query-struct/header/`Vec` query params, JSON body, `http.With` `201`, `fails` -> `404` | `bench_app_crud_roundtrip` |
| T02 | OpenAPI 3.1 contract generation | `info`, `servers`, `tags`, multi-router `paths`, `components.schemas`, `ProblemDetails` | `bench_openapi_build` |
| T03 | Docs endpoints & HTTP semantics | `GET /openapi.json`, `GET /docs`, `GET /redoc`, `POST /docs` -> `405`, unknown route -> `404` | `bench_app_docs_routes` |
| T04 | Alternate docs UI & XSS escaping | Scalar HTML, `init_oauth`/`title`/`openapi_url` escaping in Swagger UI | `bench_docs_swagger_html`, `bench_docs_redoc_and_scalar_html` |
| T05 | Deterministic benchmark oracle | Repeated OpenAPI builds emit identical JSON and non-zero FNV-1a digest | `bench_openapi_build` |
| T06 | Structured `422` validation errors | RFC 9457 `ProblemDetails` with per-field `errors[]` (`loc`, `msg`, `type`) on invalid body/params + `Validation422` layer + OpenAPI `422` `ValidationProblem` `$ref` | `bench_validation_422` |
| T10 | Auth extractors (`Bearer` / API key) & OpenAPI `securitySchemes` | Valid Bearer/API key succeed; missing/invalid return `401` `ProblemDetails` (`WWW-Authenticate: Bearer` on Bearer); `public: true` bypasses op-level `security`; `components.securitySchemes` emitted | `bench_security_auth` |

## Backlog (Add Test Task + Benchmark When Implementing Feature)

Aligned with [docs/fastapi-parity.md](../docs/fastapi-parity.md):

| ID | Feature | Required Acceptance Criteria |
| --- | --- | --- |
| T07 | Error normalization & `5xx` redaction | `http.ProblemPolicy.Redact` default on `5xx`, consistent `application/problem+json`, no leaked internals |
| T08 | CORS middleware layer | Preflight `OPTIONS`, explicit allowed origins, credentials, `Vary: Origin`, usable standalone and via `FastApi` |
| T09 | Request logging / request-id layer | Preserves/sets request ID and duration without logging `Authorization`/secret headers |
| T11 | Pagination query extractors | Bounded `PageParams` / `CursorParams` with defaults, rejection of out-of-range values, and OpenAPI schema emission |

## Maintenance Rule

When implementing any new feature or changing existing behavior:
1. Move or add its task in this file with concrete acceptance criteria.
2. Add executable assertions in [tasks_tests.blood](tasks_tests.blood).
3. Update [reference_api.blood](reference_api.blood) (canonical usage example) and add or extend a `pub fn bench_*` in [app_bench.blood](app_bench.blood).
4. Refresh [sums.tsv](sums.tsv) only when output changes intentionally, and verify with `./scripts/check.sh && ./scripts/bench.sh`.
