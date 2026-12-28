# CRUD Endpoints, Validation, and `422` Errors

All recipes match `src/validation.blood`, `src/validation_layer.blood`, `src/testclient_tests.blood`, `benchmarks/reference_api.blood`, and Blood `v0.0.25` `pkg/http`.

## CRUD Routes & Parameter Bindings

`@derive(http.Api)` supports `@http.get`, `@http.post`, `@http.put`, `@http.patch`, `@http.delete`, `@http.head`, `@http.options`, `@http.query`, `@http.connect`, `@http.trace`, and `@http.mount`. Bind non-default sources on the operation: `@http.query_params`, `@http.query_struct` (with `@derive(http.Query)`), `@http.last_wins`, `@http.headers`, `@http.cookies`, `@http.body`, `@http.form`, `@http.raw_body`, `@http.request`.

```blood
@derive(std.Json, std.JsonSchema, Eq, Show)
pub struct Item { pub id: u64, pub name: str, pub price: i64 }

@derive(std.Json, std.JsonSchema, Eq, Show)
pub struct ItemInput { pub name: str, pub price: i64 }

@derive(http.Query, std.Json, std.JsonSchema, Eq, Show)
pub struct ItemFilter { pub limit: u64 = 20, pub cursor: Option<str> = .None }

@derive(Copy, Eq, Show)
pub enum ItemError { NotFound }

impl http.Status for ItemError {
    fn status(e: Self) -> u16 {
        match e { ItemError.NotFound => 404u16 }
    }
}

@derive(http.Api)
@http.Api(prefix: "/items", description: "Manage items")
pub service ItemsApi {
    @http.get(path: "/{id}", public: true)
    @http.query_struct(filter)
    @http.headers(tenant: "X-Tenant")
    fn get_item(id: u64, filter: ItemFilter, tenant: str) -> Item fails { ItemError }

    @http.post(path: "/", status: 201, public: true)
    fn create_item(body: ItemInput) -> http.With<Item>

    @http.put(path: "/{id}", public: true)
    fn replace_item(id: u64, body: ItemInput) -> Item

    @http.patch(path: "/{id}", public: true)
    fn patch_item(id: u64, body: ItemInput) -> Item

    @http.delete(path: "/{id}", public: true)
    fn delete_item(id: u64) -> () fails { ItemError }
}
```

- **Explicit statuses & headers:** Return `http.With<T>` using `http.With.created<T>(v)` (`201`), `http.With.ok<T>(v)` (`200`), or `http.With.new<T>(code, v)`; chain `.with_header` / `.with_added_header` as needed.
- **`DELETE` status quirk:** Returning `()` from `@http.delete` yields `204` at runtime (`benchmarks/tasks_tests.blood`), while OpenAPI defaults `EndpointContract.status` to `200` unless you pass `status: 204` on `@http.delete`.
- **Partial `PATCH` updates:** Use `std.FieldPatch<T>` (`.Unchanged`, `.Clear`, `.Set(v)`) with `@derive(std.Json, std.JsonSchema)` to distinguish omitted JSON keys from explicit `null`.
- **Domain errors:** Declare `fails { ItemError }` and implement `http.Status`; unmatched business errors (e.g. `404`, `409`) pass through `Validation422` untouched.

## Multi-Field Validation (`Validator` & `ValidationProblem`)

`src/validation.blood` exports `VALIDATION_STATUS` (`422u16`), `VALIDATION_TITLE` (`"Unprocessable Entity"`), `ValidationError`, `ValidationProblem`, and `Validator`.

```blood
let v = bloodyfast.Validator.new()
v.non_empty(["body", "name"], input.name)
v.min_len(["body", "code"], code, 3u64)
v.max_len(["body", "tag"], tag, 16u64)
v.gt(["body", "price"], price, 0.0)
v.ge(["query", "limit"], limit, 1i64)
v.lt(["query", "discount"], discount, 100i64)
v.le(["query", "pct"], pct, 100i64)
v.in_range(["query", "page"], page, 1i64, 50i64)
v.min_items(["body", "tags"], tags.view_of(), 1u64)
v.max_items(["body", "extra"], extra.view_of(), 10u64)
v.check(["header", "X-Token"], has_token, "missing token", "missing")
// Also: v.push(ValidationError.new(loc, msg, err_type)), v.is_ok(), v.len()
let res: Result<(), bloodyfast.ValidationProblem> = v.finish()
// Or directly: let http_res: http.Response = v.into_response()
```

- `ValidationError { pub loc: Vec<str>, pub msg: str, @std.Json(rename: "type") pub err_type: str }` matches FastAPI's `{ "loc": [...], "msg": "...", "type": "..." }`.
- `ValidationProblem { @std.Json(flatten: true) pub problem: http.ProblemDetails, pub errors: Vec<ValidationError> }` supports `.with_detail(...)`, `.into_response()`, `http.IntoResponse`, and `std.JsonSchema`.
- `min_len` / `max_len` count Unicode scalar values (`s.chars()`). `gt` / `ge` / `lt` / `le` / `in_range` reject `NaN` via `std.Ord.unordered<T>`.

## `Validation422` Normalization Layer

Enable via `FastApi.with_validation_422()` (unified stack) or standalone `provide { bloodyfast.Validation422 }`. Direct helper: `bloodyfast.normalize_validation_response(move res: http.Response) -> http.Response`.

| Incoming `pkg/http` response (`application/problem+json`) | Normalized `422` `ValidationProblem` |
| --- | --- |
| `422` `http.JsonBodyProblem` (without `"errors"`) | `loc`: `["body", field]` or `["body"]`; `type`: `"missing"` if `found == "missing value"` else `"json_invalid"` |
| `400` query (`missing required` / `duplicate` / `invalid` / `malformed`) | `loc`: `["query", name]` or `["query"]`; `type`: `"missing"` / `"value_error.duplicate"` / `"value_error.invalid"` / `"value_error.malformed"` |
| `400` header (`missing required` / `invalid`) | `loc`: `["header", name]`; `type`: `"missing"` / `"value_error.invalid"` |
| `400` cookie (`missing required` / `invalid`) | `loc`: `["cookie", name]`; `type`: `"missing"` / `"value_error.invalid"` |
| `400` form (`missing required` / `duplicate` / `invalid` / `malformed`) | `loc`: `["body", name]` or `["body"]`; same error types as query |
| `400` path percent-escape / UTF-8 | `loc`: `["path"]`; `type`: `"value_error.malformed"` |
| `404` path (`missing` / `invalid` / `value overflows` / `expected`) | `loc`: `["path"]`; `type`: `"missing"` / `"value_error.invalid"` / `"value_error.overflow"` / `"type_error.path"` |

All other responses (`2xx`/`3xx`, non-problem media types, existing `ValidationProblem` containing `"errors"`, custom `400`/`404`/`409`) pass through unchanged, preserving headers.

## `where` Refinement Types

Use Blood refinement types for domain invariants:

```blood
type Percent = u64 where self <= 100
```

- Constructor `Percent(n)` traps when broken; `Percent.check(n)` returns `Option<Percent>`.
- Automatic JSON Schema emission for `where` refinements is not yet implemented (`docs/fastapi-parity.md`). Register custom JSON Schema bounds via `SchemaRegistry.register_schema` or `FastApi.with_raw_schema` when needed in OpenAPI.
