# Security Policy

> [!WARNING]
> BloodyFast is **early alpha** software targeting Blood `v0.0.25`. APIs are evolving and it has **not** undergone an independent security audit. Do not expose unreviewed alpha deployments to untrusted production traffic without your own controls.

## Supported Versions

| Version | Blood Target | Supported |
| --- | --- | --- |
| `0.1.x` (alpha, `main`) | `v0.0.25` | Yes (best-effort fixes) |
| Older commits | `< v0.0.25` | No |

## Reporting a Vulnerability

Please **do not** report security vulnerabilities through public GitHub issues or pull requests.

Instead, report privately via **GitHub Private Vulnerability Reporting**:

1. Open the repository's **Security** tab at `https://github.com/ashfromsky/bloodyfast/security/advisories/new`.
2. Include a clear description, affected file(s)/API(s), minimal reproduction steps (prefer an in-memory `TestClient` snippet), and potential impact.

If private vulnerability reporting is unavailable in your view, open a minimal issue asking a maintainer for a private contact channel **without** posting exploit details or secrets.

## Security Design Notes

- **Fail-closed error redaction:** `http.ProblemPolicy.Redact` omits internal details on `5xx` responses; use `.Redact` (not `.IncludeDetails`) outside dev/tests.
- **HTML / JS escaping:** Embedded OpenAPI URLs, titles, OAuth configs, and Swagger parameters pass through `html.escape_attr`, `html.escape_text`, and `html.escape_js_value` (`html_safe_json`) to prevent script injection in `/docs`, `/redoc`, and Scalar.
- **Fail-closed CORS:** `http.CorsConfig.allow_origins` defaults to `[]`; wildcard `"*"` is ignored when `allow_credentials: true`.
- **Safe request logging:** `RequestLog` emits only `method`, `path`, `status`, and `duration_ns` — query strings and request headers (including `Authorization` and cookies) are intentionally omitted.
- **Strict Bearer extraction:** `http.bearer_token` / `extract_bearer` reject empty tokens, whitespace, control bytes, DEL, and non-ASCII bytes.
- **No external runtime secrets:** Never commit `.env` files, keys, tokens, or real credentials to tests, examples, or benchmarks.
