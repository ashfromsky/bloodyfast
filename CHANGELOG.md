# Changelog

All notable changes to `bloodyfast` will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project targets [Semantic Versioning](https://semver.org/) once `1.0.0` is reached. During alpha (`0.1.0`), breaking changes may occur between minor updates.

## [Unreleased]

### Added
- **Cross-framework CRUD benchmark suite (`bench/crud/`):**
  - Parity-verified CRUD service implementations for `bloodyfast` (`WORKERS=1`, `6`, `12` with `SO_REUSEPORT` + `io_uring`), `axum` (Tokio `rt-multi-thread`), and `fastapi` (single-worker `uvicorn`).
  - HTTP/1.1 keep-alive load generator (`bench/crud/loadgen.go`) with method/header/body/status assertions and CSV export.
  - 10-scenario suite runner (`run_suite.sh`), raw CSV (`suite_results.csv`), and analytical reports (`RESULTS.md`, `SUITE_RESULTS.md`).
- **Alpha release readiness docs & assets:**
  - Promotional benchmark comparison banners vs Axum and FastAPI in `docs/assets/` and `README.md`.
  - Expanded `README.md` covering framework specifics, architecture, full feature matrix, dependency setup, benchmarks, and alpha limitations.
  - Community and governance documents: `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md`, `SUPPORT.md`, `CHANGELOG.md`, PR template, and issue templates.

### Changed
- **Hot-path performance optimizations:**
  - Fast-path unconditional wildcard CORS header assignment and built-in route dispatch in `src/app.blood` and `src/cors.blood`.
  - Cold-path error normalization guards and single-parse `422` handling in `src/errors.blood` and `src/validation_layer.blood`.
- Synced stale documentation notes in `skills/bloodyfast/` and `docs/fastapi-parity.md` to match `main`.

## [0.1.0-alpha] — Initial Foundation (Blood `v0.0.25`)

### Added
- **OpenAPI `3.1.0` generator (`src/openapi/`):** `ApiDoc`, `OpenApiConfig`, `OpenApiServer`, `OpenApiTag`, and `SchemaRegistry` with `$ref` JSON Pointer escaping, query-struct expansion, `requestBody` emission, and `422` / `default` problem responses.
- **Interactive docs UI (`src/docs.blood`, `src/swagger_theme.blood`):** `GET /openapi.json`, `GET /docs` (animated BloodyFast dark-crimson Swagger UI theme by default, `.Default` theme option, or `.Scalar`), and `GET /redoc`, all escaped via `html.escape_*`.
- **Structured `422` validation (`src/validation.blood`, `src/validation_layer.blood`):** `ValidationError`, `ValidationProblem` (RFC 9457 `ProblemDetails` flattened + `errors[]`), multi-field `Validator`, and `Validation422` layer normalizing `pkg/http` param/body parse errors.
- **Security schemes & auth extractors (`src/security.blood`):** `SecurityScheme` (`HttpBearer`, `ApiKey`), `ApiKeyIn`, `FastApi.with_bearer_auth` / `.with_api_key_auth` / `.with_security_scheme`, OpenAPI `components.securitySchemes` + operation-level `security` gated by `public: true`, and `extract_bearer` / `extract_api_key` helpers with `401` `ProblemDetails` responses.
- **Middleware layers:** standalone `Cors` (`src/cors.blood`), `ErrorFormat` (`src/errors.blood`), `RequestLog` (`src/logging.blood`), and unified flat `bloodyfast.App` (`src/app.blood`) with `.with_cors`, `.with_error_format`, `.with_validation_422`, and `.with_health`.
- **In-memory test kit (`src/testclient.blood`):** zero-socket `TestClient` and `TestResponse` with chainable status, substring, RFC 9457 problem, and validation field assertions.
- **Examples, benchmarks & agent skills:** runnable `examples/hello_api.blood`, `benchmarks/` deterministic FNV-1a CI gate (`sums.tsv`, `tasks_tests.blood`, `TASKS.md`), GitHub Actions CI (`.github/workflows/ci.yml`), and coding-agent skill (`skills/bloodyfast/SKILL.md`).
