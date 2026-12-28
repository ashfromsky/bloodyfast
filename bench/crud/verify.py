#!/usr/bin/env python3
import argparse
import json
import sys
import urllib.error
import urllib.request

TOKEN = "secret-token"


def request(
    base_url: str,
    method: str,
    path: str,
    body: dict | None = None,
    headers: dict[str, str] | None = None,
) -> tuple[int, dict[str, str], bytes]:
    req_headers = dict(headers or {})
    data = None
    if body is not None:
        data = json.dumps(body).encode("utf-8")
        req_headers.setdefault("Content-Type", "application/json")
    req = urllib.request.Request(
        f"{base_url}{path}", data=data, headers=req_headers, method=method
    )
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            hdrs = {k.lower(): v for k, v in resp.headers.items()}
            return resp.status, hdrs, resp.read()
    except urllib.error.HTTPError as err:
        hdrs = {k.lower(): v for k, v in err.headers.items()}
        return err.code, hdrs, err.read()


def parse_json(raw: bytes, label: str):
    try:
        return json.loads(raw.decode("utf-8"))
    except Exception as exc:
        raise AssertionError(f"{label}: invalid JSON ({exc}): {raw!r}") from exc


def extract_error_fields(payload) -> set[str]:
    entries = []
    if isinstance(payload, dict):
        if isinstance(payload.get("errors"), list):
            entries = payload["errors"]
        elif isinstance(payload.get("detail"), list):
            entries = payload["detail"]
    fields: set[str] = set()
    for entry in entries:
        if isinstance(entry, dict) and isinstance(entry.get("loc"), list):
            for seg in entry["loc"]:
                fields.add(str(seg))
    return fields


def assert_status(actual: int, expected: int, label: str, raw: bytes) -> None:
    if actual != expected:
        raise AssertionError(f"{label}: expected {expected}, got {actual}: {raw!r}")


def assert_unauthorized(status: int, hdrs: dict[str, str], label: str, raw: bytes) -> None:
    assert_status(status, 401, label, raw)
    www = hdrs.get("www-authenticate", "")
    if "bearer" not in www.lower():
        raise AssertionError(f"{label}: missing WWW-Authenticate: Bearer, got {www!r}")


def verify(base_url: str) -> None:
    base = base_url.rstrip("/")
    auth = {"Authorization": f"Bearer {TOKEN}"}

    st, _, raw = request(base, "GET", "/health")
    assert_status(st, 200, "GET /health", raw)
    assert parse_json(raw, "GET /health") == {"status": "ok"}

    st, _, raw = request(base, "GET", "/items")
    assert_status(st, 200, "GET /items", raw)
    items = parse_json(raw, "GET /items")
    assert isinstance(items, list) and len(items) >= 2
    ids = {item["id"] for item in items}
    assert {1, 2}.issubset(ids), f"expected seeded IDs 1 and 2, got {ids}"

    st, _, raw = request(base, "GET", "/items/1")
    assert_status(st, 200, "GET /items/1", raw)
    item1 = parse_json(raw, "GET /items/1")
    assert item1["id"] == 1
    assert {"id", "name", "price", "in_stock"}.issubset(item1.keys())

    st, _, raw = request(base, "GET", "/items/99999")
    assert_status(st, 404, "GET /items/99999", raw)

    st, hdrs, raw = request(base, "POST", "/items", {"name": "NoAuth", "price": 100})
    assert_unauthorized(st, hdrs, "POST /items (no token)", raw)

    st, hdrs, raw = request(
        base,
        "POST",
        "/items",
        {"name": "", "price": 0},
        headers={"Authorization": "Bearer wrong-token"},
    )
    assert_unauthorized(st, hdrs, "POST /items (wrong token)", raw)

    st, hdrs, raw = request(base, "POST", "/items", {"name": "", "price": 0})
    assert_unauthorized(st, hdrs, "POST /items (no token + invalid body)", raw)

    st, _, raw = request(base, "POST", "/items", {"name": "", "price": 0}, headers=auth)
    assert_status(st, 422, "POST /items (empty name + zero price)", raw)
    fields = extract_error_fields(parse_json(raw, "POST /items 422"))
    assert {"name", "price"}.issubset(fields), f"expected name & price errors, got {fields}"

    st, _, raw = request(
        base, "POST", "/items", {"name": "x" * 101, "price": 100}, headers=auth
    )
    assert_status(st, 422, "POST /items (name > 100)", raw)
    fields = extract_error_fields(parse_json(raw, "POST /items name>100 422"))
    assert "name" in fields, f"expected name error, got {fields}"

    st, _, raw = request(
        base, "POST", "/items", {"name": "ParityItem", "price": 4200}, headers=auth
    )
    assert_status(st, 201, "POST /items (valid)", raw)
    created = parse_json(raw, "POST /items 201")
    new_id = created["id"]
    assert created["name"] == "ParityItem"
    assert created["price"] == 4200
    assert created["in_stock"] is True

    st, _, raw = request(base, "GET", f"/items/{new_id}")
    assert_status(st, 200, f"GET /items/{new_id}", raw)
    assert parse_json(raw, "GET created item") == created

    updated_body = {"name": "ParityUpdated", "price": 9900, "in_stock": False}
    st, hdrs, raw = request(base, "PUT", f"/items/{new_id}", updated_body)
    assert_unauthorized(st, hdrs, f"PUT /items/{new_id} (no token)", raw)

    st, _, raw = request(
        base, "PUT", f"/items/{new_id}", {"name": "", "price": -5}, headers=auth
    )
    assert_status(st, 422, f"PUT /items/{new_id} (invalid)", raw)

    st, _, raw = request(base, "PUT", f"/items/{new_id}", updated_body, headers=auth)
    assert_status(st, 200, f"PUT /items/{new_id} (valid)", raw)
    updated = parse_json(raw, "PUT /items 200")
    assert updated == {"id": new_id, **updated_body}

    st, _, raw = request(base, "PUT", "/items/99999", updated_body, headers=auth)
    assert_status(st, 404, "PUT /items/99999", raw)

    st, hdrs, raw = request(base, "DELETE", f"/items/{new_id}")
    assert_unauthorized(st, hdrs, f"DELETE /items/{new_id} (no token)", raw)

    st, _, raw = request(base, "DELETE", f"/items/{new_id}", headers=auth)
    assert_status(st, 204, f"DELETE /items/{new_id}", raw)

    st, _, raw = request(base, "GET", f"/items/{new_id}")
    assert_status(st, 404, f"GET /items/{new_id} (after delete)", raw)

    st, _, raw = request(base, "DELETE", f"/items/{new_id}", headers=auth)
    assert_status(st, 404, f"DELETE /items/{new_id} (repeat)", raw)

    st, hdrs, raw = request(
        base,
        "OPTIONS",
        "/items",
        headers={
            "Origin": "https://example.com",
            "Access-Control-Request-Method": "POST",
            "Access-Control-Request-Headers": "Authorization, Content-Type",
        },
    )
    assert st in (200, 204), f"OPTIONS /items: expected 200/204, got {st}: {raw!r}"
    acao = hdrs.get("access-control-allow-origin", "")
    assert acao == "*", f"OPTIONS /items: expected ACAO '*', got {acao!r}"

    st, _, raw = request(base, "GET", "/openapi.json")
    assert_status(st, 200, "GET /openapi.json", raw)
    spec = parse_json(raw, "GET /openapi.json")
    paths = spec.get("paths", {})
    assert "/items" in paths and "/items/{id}" in paths, f"missing paths: {list(paths)}"
    schemes = spec.get("components", {}).get("securitySchemes", {})
    has_bearer = any(
        isinstance(s, dict)
        and s.get("type") == "http"
        and str(s.get("scheme", "")).lower() == "bearer"
        for s in schemes.values()
    )
    assert has_bearer, f"missing http bearer scheme in {schemes}"

    st, hdrs, raw = request(base, "GET", "/docs")
    assert_status(st, 200, "GET /docs", raw)
    ct = hdrs.get("content-type", "")
    assert "text/html" in ct.lower(), f"GET /docs: expected text/html, got {ct!r}"
    assert "swagger" in raw.decode("utf-8", errors="ignore").lower(), "GET /docs: missing swagger"

    print(f"PASS: all parity checks passed for {base}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Shared e2e CRUD parity suite")
    parser.add_argument("--url", default="http://127.0.0.1:8000")
    args = parser.parse_args()
    verify(args.url)
    return 0


if __name__ == "__main__":
    sys.exit(main())
