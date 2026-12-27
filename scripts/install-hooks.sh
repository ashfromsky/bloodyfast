#!/usr/bin/env sh
set -eu

repo_root="$(git rev-parse --show-toplevel)"
chmod +x "$repo_root/.githooks/pre-push" "$repo_root/scripts/check.sh" "$repo_root/scripts/bench.sh"
git -C "$repo_root" config core.hooksPath .githooks
echo "Configured core.hooksPath=.githooks (pre-push runs check.sh + bench.sh)."
