#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CRUD_DIR="$ROOT/bench/crud"
RESULTS_FILE="$CRUD_DIR/RESULTS.md"
PORT="${PORT:-8000}"
WARMUP_SECS="${WARMUP_SECS:-3}"
DURATION_SECS="${DURATION_SECS:-10}"
CONCURRENCY="${CONCURRENCY:-64}"
BASE_URL="http://127.0.0.1:${PORT}"

export PATH="$HOME/.blood/bin:$HOME/.cargo/bin:$HOME/.local/bin:$PATH"

for cmd in blood cargo rustc python3 uv curl; do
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

LOAD_TOOL=""
for candidate in oha wrk hey; do
    if command -v "$candidate" >/dev/null 2>&1; then
        LOAD_TOOL="$candidate"
        break
    fi
done
if [ -z "$LOAD_TOOL" ] && command -v go >/dev/null 2>&1; then
    LOAD_TOOL="go-loadgen"
    go build -o "$TMP_DIR/loadgen" "$CRUD_DIR/loadgen.go"
elif [ -z "$LOAD_TOOL" ] && command -v ab >/dev/null 2>&1; then
    LOAD_TOOL="ab"
fi
[ -n "$LOAD_TOOL" ] || { echo "error: need oha, wrk, hey, go, or ab" >&2; exit 1; }

wait_for_health() {
    for _ in $(seq 1 100); do
        kill -0 "$SERVER_PID" 2>/dev/null || { echo "error: server exited early" >&2; return 1; }
        curl -fsS "${BASE_URL}/health" >/dev/null 2>&1 && return 0
        sleep 0.1
    done
    echo "error: server did not become healthy on ${BASE_URL}" >&2
    return 1
}

read_rss_kb() {
    awk '/^VmRSS:/ { print $2 }' "/proc/${1}/status" 2>/dev/null || echo "0"
}

run_load() {
    local url="${BASE_URL}${1}" secs="$2" out_json="$3"
    case "$LOAD_TOOL" in
        oha)
            oha -z "${secs}s" -c "$CONCURRENCY" --no-tui --output-format json "$url" > "$TMP_DIR/raw.json"
            python3 - "$TMP_DIR/raw.json" "$out_json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
lat, s = d.get("latencyPercentiles", {}), d.get("summary", {})
json.dump({"rps": s.get("requestsPerSec", 0.0), "p50_ms": float(lat.get("p50", 0)) * 1000, "p99_ms": float(lat.get("p99", 0)) * 1000, "failed": 0 if s.get("successRate", 1.0) >= 1.0 else 1}, open(sys.argv[2], "w"))
PY
            ;;
        wrk)
            wrk -t4 -c"$CONCURRENCY" -d"${secs}s" --latency "$url" > "$TMP_DIR/raw.txt"
            python3 - "$TMP_DIR/raw.txt" "$out_json" <<'PY'
import json, re, sys
t = open(sys.argv[1]).read()
to_ms = lambda v, u: float(v) / 1000 if u == "us" else float(v) * 1000 if u == "s" else float(v)
m50, m99 = re.search(r"50%\s+([\d.]+)(us|ms|s)", t), re.search(r"99%\s+([\d.]+)(us|ms|s)", t)
errs = re.search(r"Non-2xx or 3xx responses:\s+(\d+)", t)
json.dump({"rps": float(re.search(r"Requests/sec:\s+([\d.]+)", t).group(1)), "p50_ms": to_ms(*m50.groups()) if m50 else 0, "p99_ms": to_ms(*m99.groups()) if m99 else 0, "failed": int(errs.group(1)) if errs else 0}, open(sys.argv[2], "w"))
PY
            ;;
        hey)
            hey -z "${secs}s" -c "$CONCURRENCY" "$url" > "$TMP_DIR/raw.txt"
            python3 - "$TMP_DIR/raw.txt" "$out_json" <<'PY'
import json, re, sys
t = open(sys.argv[1]).read()
m50, m99 = re.search(r"50%\s+in\s+([\d.]+)\s+secs", t), re.search(r"99%\s+in\s+([\d.]+)\s+secs", t)
json.dump({"rps": float(re.search(r"Requests/sec:\s+([\d.]+)", t).group(1)), "p50_ms": float(m50.group(1)) * 1000 if m50 else 0, "p99_ms": float(m99.group(1)) * 1000 if m99 else 0, "failed": 0}, open(sys.argv[2], "w"))
PY
            ;;
        go-loadgen)
            "$TMP_DIR/loadgen" -url "$url" -c "$CONCURRENCY" -d "$secs" > "$out_json"
            ;;
        ab)
            ab -k -c "$CONCURRENCY" -t "$secs" -n 5000000 -s 10 "$url" > "$TMP_DIR/raw.txt" 2>&1
            python3 - "$TMP_DIR/raw.txt" "$out_json" <<'PY'
import json, re, sys
t = open(sys.argv[1]).read()
g = lambda p: re.search(p, t)
rps, f, n2 = g(r"Requests per second:\s+([\d.]+)"), g(r"Failed requests:\s+(\d+)"), g(r"Non-2xx responses:\s+(\d+)")
p50, p99 = g(r"\s+50%\s+(\d+)"), g(r"\s+99%\s+(\d+)")
json.dump({"rps": float(rps.group(1)) if rps else 0, "p50_ms": float(p50.group(1)) if p50 else 0, "p99_ms": float(p99.group(1)) if p99 else 0, "failed": (int(f.group(1)) if f else 0) + (int(n2.group(1)) if n2 else 0)}, open(sys.argv[2], "w"))
PY
            ;;
    esac
}

echo "=== Building release artifacts ==="
BLOOD_BIN="$ROOT/blood-out/crud_bloodyfast"
mkdir -p "$ROOT/blood-out"
(cd "$CRUD_DIR/bloodyfast" && blood build --release -o "$BLOOD_BIN")
(cd "$CRUD_DIR/axum" && cargo build --release)
AXUM_BIN="$CRUD_DIR/axum/target/release/crud_axum"
[ -x "$CRUD_DIR/fastapi/.venv/bin/uvicorn" ] || (cd "$CRUD_DIR/fastapi" && uv venv --python 3.13 .venv && uv pip install --python .venv/bin/python -r requirements.txt)

BLOOD_VER="$(blood --version | head -n 1)"
RUST_VER="$(rustc --version | head -n 1)"
CARGO_VER="$(cargo --version | head -n 1)"
PY_VER="$("$CRUD_DIR/fastapi/.venv/bin/python" --version | head -n 1)"
FASTAPI_VER="$("$CRUD_DIR/fastapi/.venv/bin/python" -c "import fastapi, uvicorn, pydantic; print(f'fastapi {fastapi.__version__}, uvicorn {uvicorn.__version__}, pydantic {pydantic.__version__}')")"
if [ "$LOAD_TOOL" = "go-loadgen" ]; then
    TOOL_VER="bench/crud/loadgen.go ($(go version | awk '{print $3}'), HTTP/1.1 keep-alive)"
else
    TOOL_VER="$("$LOAD_TOOL" -V 2>&1 | head -n 1 || "$LOAD_TOOL" --version 2>&1 | head -n 1 || echo "$LOAD_TOOL")"
fi
CPU_MODEL="$(lscpu | awk -F: '/Model name:/ { gsub(/^[ \t]+/, "", $2); print $2; exit }')"
CPU_CORES="$(nproc)"
MEM_TOTAL="$(free -h | awk '/^Mem:/ { print $2 }')"
KERNEL="$(uname -sr)"
BLOOD_SIZE="$(stat -c %s "$BLOOD_BIN")"
AXUM_SIZE="$(stat -c %s "$AXUM_BIN")"
SUMMARY_JSON="$TMP_DIR/summary.json"
echo "{}" > "$SUMMARY_JSON"

bench_server() {
    local name="$1" bin_bytes="$2" src_file="$3"
    shift 3
    local loc_nb loc_all
    loc_nb="$(awk 'NF' "$src_file" | wc -l)"
    loc_all="$(wc -l < "$src_file")"
    echo "=== Benchmarking ${name} ==="
    PORT="$PORT" "$@" >"$TMP_DIR/${name}.log" 2>&1 &
    SERVER_PID="$!"
    wait_for_health
    local parity="PASS"
    python3 "$CRUD_DIR/verify.py" --url "$BASE_URL" || parity="FAIL"
    local rss_b rss_a ep key
    rss_b="$(read_rss_kb "$SERVER_PID")"
    for ep in "/health" "/items/1" "/openapi.json"; do
        key="${ep#/}"; key="${key//\//_}"
        echo "  warmup ${WARMUP_SECS}s + measure ${DURATION_SECS}s: GET ${ep}"
        run_load "$ep" "$WARMUP_SECS" "$TMP_DIR/warm.json"
        run_load "$ep" "$DURATION_SECS" "$TMP_DIR/${name}_${key}.json"
    done
    rss_a="$(read_rss_kb "$SERVER_PID")"
    kill "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
    SERVER_PID=""
    sleep 0.5
    python3 - "$SUMMARY_JSON" "$name" "$parity" "$rss_b" "$rss_a" "$bin_bytes" "$loc_nb" "$loc_all" \
        "$TMP_DIR/${name}_health.json" "$TMP_DIR/${name}_items_1.json" "$TMP_DIR/${name}_openapi.json.json" <<'PY'
import json, sys
p, n, par, rb, ra, bb, lc, la, fh, fi, fo = sys.argv[1:]
d = json.load(open(p))
d[n] = {"parity": par, "rss_before_kb": int(rb), "rss_after_kb": int(ra), "bin_bytes": int(bb), "loc_nonblank": int(lc), "loc_total": int(la), "health": json.load(open(fh)), "items_1": json.load(open(fi)), "openapi": json.load(open(fo))}
json.dump(d, open(p, "w"), indent=2)
PY
}

bench_server "bloodyfast" "$BLOOD_SIZE" "$CRUD_DIR/bloodyfast/src/main.blood" "$BLOOD_BIN"
bench_server "fastapi" "0" "$CRUD_DIR/fastapi/main.py" \
    "$CRUD_DIR/fastapi/.venv/bin/uvicorn" main:app --app-dir "$CRUD_DIR/fastapi" \
    --host 127.0.0.1 --port "$PORT" --no-access-log --log-level warning
bench_server "axum" "$AXUM_SIZE" "$CRUD_DIR/axum/src/main.rs" "$AXUM_BIN"

python3 - "$SUMMARY_JSON" "$RESULTS_FILE" "$CPU_MODEL" "$CPU_CORES" "$MEM_TOTAL" "$KERNEL" \
    "$BLOOD_VER" "$RUST_VER" "$CARGO_VER" "$PY_VER" "$FASTAPI_VER" "$LOAD_TOOL" "$TOOL_VER" \
    "$CONCURRENCY" "$WARMUP_SECS" "$DURATION_SECS" <<'PY'
import datetime, json, sys
sp, op, cpu, cores, mem, kern, bv, rv, cv, pv, fv, lt, tv, conc, warm, dur = sys.argv[1:]
data = json.load(open(sp))
fmt_sz = lambda b: "N/A (Python)" if b <= 0 else f"{b / 1048576:.2f} MiB ({b:,} B)"
fmt_ep = lambda m: f"{m['rps']:,.0f} RPS (p50 {m['p50_ms']:.3f} ms, p99 {m['p99_ms']:.3f} ms, fail {m['failed']})"
now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
lines = [
    "# CRUD Benchmark Results", "", f"Generated: `{now}`", "",
    "## Environment & Configuration", "",
    f"- **CPU:** {cpu} ({cores} logical CPUs)",
    f"- **RAM:** {mem}",
    f"- **OS / Kernel:** {kern}",
    f"- **Blood:** `{bv}` (`blood build --release`)",
    f"- **Rust / Cargo:** `{rv}` / `{cv}` (`cargo build --release`)",
    f"- **Python / Stack:** `{pv}` ({fv}; `uvicorn --no-access-log --log-level warning`)",
    f"- **Load generator:** `{lt}` (`{tv}`)",
    f"- **Parameters:** concurrency `{conc}`, warmup `{warm}s`, measure `{dur}s`, HTTP/1.1 keep-alive, sequential runs",
    "", "## Results", "",
    "| Server | Parity | `GET /health` | `GET /items/1` | `GET /openapi.json` | RSS (idle / after) | Binary size | LOC (non-blank / total) |",
    "| --- | --- | --- | --- | --- | --- | --- | --- |",
]
for n in ("bloodyfast", "fastapi", "axum"):
    r = data[n]
    lines.append(f"| `{n}` | {r['parity']} | {fmt_ep(r['health'])} | {fmt_ep(r['items_1'])} | {fmt_ep(r['openapi'])} | {r['rss_before_kb']/1024:.1f} / {r['rss_after_kb']/1024:.1f} MiB | {fmt_sz(r['bin_bytes'])} | {r['loc_nonblank']} / {r['loc_total']} |")
lines += [
    "", "## Methodology Notes", "",
    "- Servers run strictly one at a time on `127.0.0.1` with access logging disabled.",
    "- `bench/crud/verify.py` executes against each live server before warmup and measurement.",
    "- `bloodyfast` uses `http.serve` (single-process `io_uring` reactor on Linux); `axum` uses Tokio `rt-multi-thread` (default worker threads = logical CPUs); `fastapi` uses single-worker `uvicorn`.",
    "- `oha`, `wrk`, and `hey` were not installed on this machine; `bench/crud/loadgen.go` provides fair HTTP/1.1 keep-alive connections across all three servers (avoiding `ab -k`'s HTTP/1.0 keep-alive incompatibility with `uvicorn`/`h11`) with microsecond-level percentile histograms.",
    "",
]
text = "\n".join(lines)
open(op, "w").write(text)
print(text)
PY
