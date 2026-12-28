#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CRUD_DIR="$ROOT/bench/crud"
PORT="${PORT:-8000}"
WARMUP_SECS="${WARMUP_SECS:-2}"
MEASURE_SECS="${MEASURE_SECS:-5}"
RESULTS_CSV="${RESULTS_CSV:-$CRUD_DIR/suite_results.csv}"
SKIP_BUILD="${SKIP_BUILD:-0}"
BASE_URL="http://127.0.0.1:${PORT}"
AUTH_HEADER="Authorization: Bearer secret-token"
JSON_HEADER="Content-Type: application/json"

export PATH="$HOME/.blood/bin:$HOME/.cargo/bin:$HOME/.local/bin:$PATH"

for cmd in go blood cargo rustc python3 uv curl; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "error: missing '$cmd'" >&2; exit 1; }
done

TMP_DIR="$(mktemp -d)"
SERVER_PID=""
cleanup() {
    if [ -n "$SERVER_PID" ] && kill -0 "$SERVER_PID" 2>/dev/null; then
        kill "$SERVER_PID" 2>/dev/null || true
        wait "$SERVER_PID" 2>/dev/null || true
    fi
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT

LOADGEN="$TMP_DIR/loadgen"
go build -o "$LOADGEN" "$CRUD_DIR/loadgen.go"

BLOOD_BIN="$ROOT/blood-out/crud_bloodyfast"
AXUM_BIN="$CRUD_DIR/axum/target/release/crud_axum"
UVICORN_BIN="$CRUD_DIR/fastapi/.venv/bin/uvicorn"

if [ "$SKIP_BUILD" != "1" ]; then
    echo "=== Building release artifacts ==="
    mkdir -p "$ROOT/blood-out"
    (cd "$CRUD_DIR/bloodyfast" && blood build --release -o "$BLOOD_BIN")
    (cd "$CRUD_DIR/axum" && cargo build --release)
    [ -x "$UVICORN_BIN" ] || (cd "$CRUD_DIR/fastapi" && uv venv --python 3.13 .venv && uv pip install --python .venv/bin/python -r requirements.txt)
fi

wait_for_health() {
    for _ in $(seq 1 100); do
        kill -0 "$SERVER_PID" 2>/dev/null || { echo "error: server exited early" >&2; return 1; }
        curl -fsS "${BASE_URL}/health" >/dev/null 2>&1 && return 0
        sleep 0.1
    done
    echo "error: server did not become healthy on ${BASE_URL}" >&2
    return 1
}

read_rss_mb() {
    awk '/^VmRSS:/ { printf "%.1f", $2 / 1024.0; found=1 } END { if (!found) print "0.0" }' "/proc/${1}/status" 2>/dev/null || echo "0.0"
}

run_scenario() {
    local server="$1" scenario="$2" conc="$3" method="$4" path="$5" expect_status="$6" body="$7"
    shift 7
    local -a args=(
        -url "${BASE_URL}${path}"
        -c "$conc"
        -method "$method"
        -expect-status "$expect_status"
        -csv-row
    )
    if [ -n "$body" ]; then
        args+=(-body "$body")
    fi
    local hdr
    for hdr in "$@"; do
        args+=(-header "$hdr")
    done

    local rss_b row rss_a
    rss_b="$(read_rss_mb "$SERVER_PID")"
    "$LOADGEN" -d "$WARMUP_SECS" "${args[@]}" >/dev/null
    row="$("$LOADGEN" -d "$MEASURE_SECS" "${args[@]}")"
    rss_a="$(read_rss_mb "$SERVER_PID")"

    printf "%s,%s,%s,%s,%s,%s,%s,%s,%s\n" \
        "$scenario" "$server" "$conc" "$method" "$path" "$expect_status" "$row" "$rss_b" "$rss_a" >> "$OUT_TMP"
    printf "  %-20s c=%-3s expect=%s -> %s (RSS %s -> %s MiB)\n" \
        "$scenario" "$conc" "$expect_status" "$row" "$rss_b" "$rss_a"
}

bench_server() {
    local server="$1" cors_status="$2" workers="$3"
    shift 3
    echo "=== Running suite on ${server} ==="
    if [ -n "$workers" ]; then
        PORT="$PORT" WORKERS="$workers" "$@" >"$TMP_DIR/${server}.log" 2>&1 &
    else
        PORT="$PORT" "$@" >"$TMP_DIR/${server}.log" 2>&1 &
    fi
    SERVER_PID="$!"
    wait_for_health
    python3 "$CRUD_DIR/verify.py" --url "$BASE_URL"
    local idle_rss final_rss
    idle_rss="$(read_rss_mb "$SERVER_PID")"
    echo "  idle RSS (post-verify): ${idle_rss} MiB"

    run_scenario "$server" "01_health" 64 GET "/health" 200 ""
    run_scenario "$server" "02_get_item" 64 GET "/items/1" 200 ""
    run_scenario "$server" "03_list_items" 64 GET "/items" 200 ""
    run_scenario "$server" "04_not_found_404" 64 GET "/items/99999" 404 ""
    run_scenario "$server" "05_auth_reject_401" 64 POST "/items" 401 \
        '{"name":"Widget","price":100,"in_stock":true}' \
        "$JSON_HEADER"
    run_scenario "$server" "06_validation_422" 64 POST "/items" 422 \
        '{"name":"","price":-5}' \
        "$AUTH_HEADER" "$JSON_HEADER"
    run_scenario "$server" "07_write_put_200" 64 PUT "/items/1" 200 \
        '{"name":"Widget","price":150,"in_stock":true}' \
        "$AUTH_HEADER" "$JSON_HEADER"
    run_scenario "$server" "08_cors_preflight" 64 OPTIONS "/items" "$cors_status" "" \
        "Origin: https://example.com" "Access-Control-Request-Method: POST"
    run_scenario "$server" "09_openapi_json" 64 GET "/openapi.json" 200 ""
    run_scenario "$server" "10_high_conc_256" 256 GET "/items/1" 200 ""

    final_rss="$(read_rss_mb "$SERVER_PID")"
    echo "  final RSS: ${final_rss} MiB"

    kill "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
    SERVER_PID=""
    sleep 0.5
}

OUT_TMP="$TMP_DIR/suite_results.csv"
echo "scenario,server,concurrency,method,path,expect_status,rps,p50_ms,p95_ms,p99_ms,fail,rss_before_mb,rss_after_mb" > "$OUT_TMP"

bench_server "bloodyfast_1w" 204 1 "$BLOOD_BIN"
bench_server "bloodyfast_6w" 204 6 "$BLOOD_BIN"
bench_server "axum" 200 "" "$AXUM_BIN"
bench_server "fastapi" 200 "" "$UVICORN_BIN" main:app --app-dir "$CRUD_DIR/fastapi" \
    --host 127.0.0.1 --port "$PORT" --no-access-log --log-level warning

cp "$OUT_TMP" "$RESULTS_CSV"
echo "=== Wrote $(( $(wc -l < "$RESULTS_CSV") - 1 )) rows to ${RESULTS_CSV} ==="
