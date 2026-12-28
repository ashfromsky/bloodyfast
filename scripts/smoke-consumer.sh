#!/usr/bin/env sh
set -eu

if ! command -v blood >/dev/null 2>&1 && [ -x "$HOME/.blood/bin/blood" ]; then
  PATH="$HOME/.blood/bin:$PATH"
  export PATH
fi

repo_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
rev="$(git -C "$repo_root" rev-parse HEAD)"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

git clone --quiet --no-hardlinks "$repo_root" "$tmp/repo"
mkdir -p "$tmp/app/src"

cat > "$tmp/app/package.blood" <<EOF
Package {
    name: "consumer_smoke"
    entry: "consumer_smoke.main"
    deps: [
        Dep { name: "bloodyfast", source: .Git { url: "file://$tmp/repo", rev: "$rev" }, caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler] }
    ]
    grants: [
        Grant { via: ["bloodyfast", "http"], caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
        Grant { via: ["bloodyfast", "http", "schedule"], caps: [.Clock] }
        Grant { via: ["bloodyfast", "http", "tls"], caps: [.Fs] }
        Grant { via: ["bloodyfast", "http", "tls.io"], caps: [.Fs, .Net] }
    ]
}
EOF

cat > "$tmp/app/src/main.blood" <<'EOF'
namespace consumer_smoke

pub fn main() -> u8 {
    let doc = bloodyfast.FastApi {
        openapi: bloodyfast.OpenApiConfig { title: "Smoke", version: "0.1.0" },
    }.build()
    if doc.openapi_json.contains("3.1.0") { 0u8 } else { 1u8 }
}
EOF

echo "==> consumer smoke: blood pkg lock && blood check"
(
  cd "$tmp/app"
  BLOOD_PKG_ALLOW_LOCAL=1 blood pkg lock
  BLOOD_PKG_ALLOW_LOCAL=1 blood check
)
