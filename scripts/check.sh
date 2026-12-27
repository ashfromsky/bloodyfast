#!/usr/bin/env sh
set -eu

if ! command -v blood >/dev/null 2>&1 && [ -x "$HOME/.blood/bin/blood" ]; then
  PATH="$HOME/.blood/bin:$PATH"
  export PATH
fi

echo "==> blood --version"
blood --version

echo "==> blood check"
blood check

echo "==> blood lint"
blood lint

echo "==> blood test"
blood test
