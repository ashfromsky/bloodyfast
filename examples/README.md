# Examples

Runnable examples demonstrating `bloodyfast` features in FastAPI style.

## `hello_api`

Minimal FastAPI-style service exposing:
- `GET /` — returns `{"message":"Hello World"}`
- `GET /items/{item_id}?q=...` — typed path + optional query parameter
- `GET /openapi.json` — OpenAPI 3.1.0 schema with `components.schemas` and `$ref`
- `GET /docs` — Swagger UI (set `docs_ui: .Scalar` for Scalar API Reference)
- `GET /redoc` — ReDoc

Run in-memory tests:
```sh
blood test examples/hello_api_tests.blood
```

Start the HTTP server locally:
```sh
blood run hello_api.main
```
(Wait for `Listening on http://127.0.0.1:8000` and open `http://127.0.0.1:8000/docs` or `http://127.0.0.1:8000/redoc`.)
