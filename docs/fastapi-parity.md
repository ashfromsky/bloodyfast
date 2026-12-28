# FastAPI Parity Matrix

Behavioral specification target: `.reference/fastapi/` (`fastapi/fastapi`).
Runtime target: Blood `v0.0.25` (`.reference/blood/pkg/http`, `std.Json`, `std.JsonSchema`, `where`, `needs`/`provide`).

Status legend:
- `native` — provided directly by `pkg/http` / `std`
- `done` — implemented and tested in `bloodyfast`
- `partial` — baseline exists, needs parity work
- `planned` — scheduled in MVP roadmap
- `deferred` — out of MVP scope

## 1. CRUD Endpoints, Parameters & Routing

| FastAPI Feature | Reference Test(s) | Blood Strategy (native vs `bloodyfast`) | Status |
| --- | --- | --- | --- |
| `GET`/`POST`/`PUT`/`PATCH`/`DELETE` routes | `tests/test_tutorial/test_first_steps/test_tutorial001_tutorial002_tutorial003.py` | Native `@derive(http.Api)` (`@http.get/post/put/patch/delete`, plus `head/options/query/connect/trace`) | `native` |
| Path parameters & typed parsing (`{id}`) | `tests/test_tutorial/test_path_params/test_tutorial001.py`, `test_tutorial002.py`, `test_tutorial004.py` | Native `@derive(http.Api)` via `http.ParamValue` | `native` |
| Query parameters (required, default, `Option<T>`, `Vec<T>`, `last_wins`) | `tests/test_tutorial/test_query_params/test_tutorial001.py`, `test_tutorial003.py`, `tests/test_query.py` | Native `@http.query_params` / `@http.last_wins` | `native` |
| Query parameter model structs | `tests/test_tutorial/test_query_param_models/test_tutorial001.py` | Native `@derive(http.Query)` + `@http.query_struct` | `native` |
| Header parameters | `tests/test_tutorial/test_header_params/test_tutorial001.py`, `test_tutorial002.py` | Native `@http.headers` | `native` |
| Cookie parameters | `tests/test_tutorial/test_cookie_params/test_tutorial001.py` | Native `@http.cookies` | `native` |
| JSON request body | `tests/test_tutorial/test_body/test_tutorial001.py`, `test_tutorial002.py` | Native `@http.body` (inferred for single struct) via `std.Json` | `native` |
| Form body (`application/x-www-form-urlencoded`) & raw bytes | `tests/test_tutorial/test_request_forms/test_tutorial001.py` | Native `@http.form` / `@http.raw_body` | `native` |
| Explicit HTTP status codes (`201`, `204`, etc.) | `tests/test_tutorial/test_response_status_code/test_tutorial001_tutorial002.py`, `tests/test_response_change_status_code.py` | Native `@http.post(status: 201)` + `http.With<T>` | `native` |
| Router prefixes, mounting & grouping | `tests/test_tutorial/test_bigger_applications/test_main.py`, `tests/test_include_router_defaults_overrides.py` | Native `@http.Api(prefix: ...)` + `@http.mount` + `http.ApiTable` | `native` |
| Per-operation tags & metadata (`summary`, `deprecated`, custom responses) | `tests/test_tutorial/test_path_operation_configurations/test_tutorial001.py`, `test_tutorial003_tutorial004.py`, `tests/test_tutorial/test_metadata/test_tutorial001.py` | `bloodyfast`: `OperationMeta` / `ExtraResponse` / `with_operation_meta` / `with_route_meta` (`tags`, `summary`, `description`, `deprecated`, `response_type`, `extra_responses`, per-op `security`) in `src/openapi/` and `src/app.blood` | `done` |
| Route ordering (static before param) & trailing-slash policy | `tests/test_tutorial/test_path_params/test_tutorial003.py`, `tests/test_router_redirect_slashes.py` | Native router matching (`pkg/http`); optional trailing-slash middleware in `bloodyfast` if needed | `planned` |
| Multipart file uploads / streaming / WebSockets | `tests/test_tutorial/test_request_files/test_tutorial001.py` | Out of initial MVP; revisit after core REST parity | `deferred` |

## 2. Model Validation & 422 Error Format

| FastAPI Feature | Reference Test(s) | Blood Strategy (native vs `bloodyfast`) | Status |
| --- | --- | --- | --- |
| Typed JSON decode & required/default/optional fields | `tests/test_tutorial/test_body/test_tutorial003.py`, `tests/test_tutorial/test_body_nested_models/test_tutorial001_tutorial002_tutorial003.py` | Native `@derive(std.Json)` (returns `422` ProblemDetails on invalid JSON in `http.internal.body_json`) | `native` |
| Numeric/string constraints on params & model fields | `tests/test_tutorial/test_path_params_numeric_validations/test_tutorial001.py`, `tests/test_tutorial/test_query_params_str_validations/test_tutorial001.py` | Native `where` refinement types + `bloodyfast` `Validator` helpers (`non_empty`, `min_len`, `max_len`, `gt`, `ge`, `lt`, `le`, `in_range`, `min_items`, `max_items`, `check`) in `src/validation.blood`; automatic `where` schema emission pending | `partial` |
| Structured `422` validation errors per field (`loc`, `msg`, `type`) | `tests/test_tutorial/test_handling_errors/test_tutorial003.py`, `tests/test_multi_body_errors.py`, `tests/test_multi_query_errors.py` | `bloodyfast`: `ValidationError`, `ValidationProblem` (RFC 9457 `ProblemDetails` flattened + `errors[]`), and multi-field `Validator` in `src/validation.blood` | `done` |
| Normalize `400` param errors from `@derive(http.Api)` to `422` (FastAPI mode) | `tests/test_query.py`, `tests/test_path.py`, `tests/test_multi_query_errors.py` | `bloodyfast`: opt-in `Validation422` `http.App` layer & `normalize_validation_response` in `src/validation_layer.blood` (covers query/header/cookie/form `400`, path `404`/`400`, and `JsonBodyProblem` `422`) | `done` |
| Domain HTTP errors (`HTTPException`-like) | `tests/test_tutorial/test_handling_errors/test_tutorial001.py`, `test_tutorial002.py`, `test_tutorial005.py` | `bloodyfast`: `HttpError` (`Status`/`Problem`/`IntoResponse`) & `bad_request`/`not_found`/`conflict`/`too_many_requests`/`internal_error` in `src/responses.blood` (note: `@derive(http.Api)` `fails { E }` only dispatches `http.Status`, omitting custom `detail` on `v0.0.25`) | `done` |
| Custom exception handlers | `tests/test_tutorial/test_handling_errors/test_tutorial004.py`, `tests/test_exception_handlers.py` | `bloodyfast`: `http.App` wrapper layer mapping statuses/problems consistently | `planned` |
| Partial update (`PATCH`) semantics (`exclude_unset`) | `tests/test_tutorial/test_body_updates/test_tutorial002.py` | Native `std.FieldPatch<T>` (supported by `std.Json` and `std.JsonSchema`) | `native` |

## 3. OpenAPI 3.1 & Documentation UI

| FastAPI Feature | Reference Test(s) | Blood Strategy (native vs `bloodyfast`) | Status |
| --- | --- | --- | --- |
| OpenAPI `3.1.0` `info`, `servers`, `tags`, `paths`, `operationId`, `summary` | `tests/test_tutorial/test_metadata/test_tutorial001.py`, `tests/test_openapi_servers.py` | `bloodyfast`: `src/openapi/` (`ApiDoc`, `OpenApiConfig`) over `http.ApiContract` | `done` |
| `parameters` (`path`, `query`, `header`, `cookie`) & query-struct expansion | `tests/test_openapi_query_parameter_extension.py`, `tests/test_tutorial/test_query_param_models/test_tutorial001.py` | `bloodyfast`: `src/openapi/` (`try_expand_query_struct`, `resolve_type_schema`) | `done` |
| `requestBody` (`application/json`, `x-www-form-urlencoded`, `octet-stream`) | `tests/test_request_body_parameters_media_type.py` | `bloodyfast`: `src/openapi/` (`build_request_body`) | `done` |
| `responses` (`2xx`, `422`, `default` RFC 9457 `ProblemDetails`) | `tests/test_additional_responses_default_validationerror.py`, `tests/test_additional_responses_custom_validationerror.py` | `bloodyfast`: `src/openapi/` emits `ValidationError` and `ValidationProblem` schemas and `$ref` in `responses["422"]` on parameterized routes (plus `ProblemDetails` on `default`) | `done` |
| `components.schemas` + `$ref` (incl. JSON Pointer escaping) | `tests/test_schema_ref_pydantic_v2.py`, `tests/test_duplicate_models_openapi.py` | `bloodyfast`: `SchemaRegistry` in `src/openapi/` | `done` |
| Hoist nested `$defs` / recursive schemas & separate input/output schemas | `tests/test_openapi_separate_input_output_schemas.py` | `bloodyfast`: extend `SchemaRegistry` (note: `std.JsonSchema` embeds subschemas directly and rejects recursive derives) | `planned` |
| `components.securitySchemes` + op-level `security` | `tests/test_top_level_security_scheme_in_openapi.py`, `tests/test_security_http_bearer.py` | `bloodyfast`: `SecurityScheme` (`HttpBearer`, `ApiKey`), `OpenApiConfig.security_schemes`, `FastApi`/`ApiDoc` `.with_security_scheme`/`.with_bearer_auth`/`.with_api_key_auth`, op-level `security` & `401` gated by `EndpointContract.is_public` | `done` |
| `GET /openapi.json` endpoint | `tests/test_application.py`, `tests/test_tutorial/test_conditional_openapi/` | `bloodyfast`: `src/app.blood` (`FastApi.build` + `bloodyfast.App` layer, cached OpenAPI JSON, disableable) | `done` |
| `GET /docs` — Swagger UI (default) + Scalar option | `tests/test_tutorial/test_configure_swagger_ui/test_tutorial001.py`, `tests/test_swagger_ui_escape.py`, `tests/test_tutorial/test_custom_docs_ui/test_tutorial001.py` | `bloodyfast`: `src/docs.blood` (`swagger_ui_html`, `scalar_html`) via `http.Response.html` + `html.escape_*` | `done` |
| `GET /redoc` — ReDoc | `tests/test_tutorial/test_custom_docs_ui/test_tutorial002.py`, `tests/test_local_docs.py` | `bloodyfast`: `src/docs.blood` (`redoc_html`) via `http.Response.html` (configurable URL / disable) | `done` |
| OpenAPI examples & route extensions (`x-*`) | `tests/test_openapi_examples.py`, `tests/test_openapi_route_extensions.py` | Post-MVP extension on `ApiDoc` | `deferred` |

## 4. Dependencies & Auth Extractors

| FastAPI Feature | Reference Test(s) | Blood Strategy (native vs `bloodyfast`) | Status |
| --- | --- | --- | --- |
| Service/DB/clock dependency injection & test overrides | `tests/test_tutorial/test_testing_dependencies/`, `tests/test_dependency_overrides.py` | Native Blood `needs { ... }` + `provide { FakeLayer }` | `native` |
| Request-scoped `Bearer` token extractor | `tests/test_security_http_bearer.py`, `tests/test_security_http_bearer_optional.py` | Native `http.bearer_token` / `http.Request.bearer` + `bloodyfast` `extract_bearer` & `unauthorized_bearer` (`401` ProblemDetails with `WWW-Authenticate: Bearer`) in `src/security.blood` | `done` |
| API Key header/query/cookie extractor | `tests/test_security_api_key_header.py`, `tests/test_security_api_key_query.py`, `tests/test_security_api_key_cookie.py` | Native `http.api_key_header` / `http.cookie_str_opt` / `http.parse_query_pairs` + `bloodyfast` `extract_api_key` & `unauthorized_api_key` (`401` ProblemDetails) in `src/security.blood` | `done` |
| Reusable pagination / common query extractors | `tests/test_tutorial/test_dependencies/test_tutorial001_tutorial001_02.py`, `test_tutorial002_tutorial003_tutorial004.py` | `bloodyfast`: ready-made `@derive(http.Query, std.Json, std.JsonSchema)` types (e.g. `PageParams`, `CursorParams`) with sensible bounds | `planned` |
| OAuth2 / OpenID Connect / Scopes / `yield` teardown deps | `tests/test_tutorial/test_security/test_tutorial003.py`, `tests/test_dependency_yield_scope.py` | Use Blood `defer`/`errdefer` for cleanup; full OAuth2 flows out of MVP | `deferred` |

## 5. Middleware & Cross-Cutting Concerns

| FastAPI Feature | Reference Test(s) | Blood Strategy (native vs `bloodyfast`) | Status |
| --- | --- | --- | --- |
| CORS (preflight `OPTIONS`, explicit origins, credentials, `Vary: Origin`) | `tests/test_tutorial/test_cors/test_tutorial001.py` | `bloodyfast`: `src/cors.blood` (`Cors` `http.App` layer over `http.CorsConfig`) and `FastApi.with_cors` inside `bloodyfast.App` | `done` |
| Request/response logging & duration middleware (`RequestId` planned for `v0.2.0`) | `tests/test_tutorial/test_middleware/test_tutorial001.py` | `bloodyfast`: `src/logging.blood` (`RequestLog` `http.App` layer with `needs { http.App, std.sys.Clock, std.Log }`, omits query/headers) | `done` |
| Error normalization & `5xx` redaction middleware | `tests/test_custom_middleware_exception.py`, `tests/test_tutorial/test_handling_errors/test_tutorial006.py` | `bloodyfast`: `src/errors.blood` (`ErrorFormat` `http.App` layer over `http.ProblemPolicy` / `http.ProblemDetails`, `Redact` default for `5xx`) and `FastApi.with_error_format` inside `bloodyfast.App` | `done` |
| Unified flat app stack & built-in health endpoint | `tests/test_application.py` | `bloodyfast`: `FastApi.with_cors`, `.with_error_format`, `.with_validation_422`, and `.with_health` wired into a single `bloodyfast.App` layer (`src/app.blood`) | `done` |
| Zero-socket in-memory test client | `tests/test_tutorial/test_testing/` | Native `http.Call.Loopback`, `http.call`, `http.call_req` + `bloodyfast.TestClient` / `TestResponse` (`src/testclient.blood`) | `done` |
