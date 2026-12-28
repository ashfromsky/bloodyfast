# Contributing to BloodyFast

Thanks for helping shape BloodyFast while it is in early alpha!

## Prerequisites

- **Blood `v0.0.25`** (installed at `~/.blood/bin/blood` or on `PATH`)
- **Clang** (required by the Blood toolchain to link binaries)
- **Git** and POSIX `sh`

Optional (only for running the cross-framework CRUD comparison in `bench/crud/`):

- Go (builds `bench/crud/loadgen.go`)
- Rust / Cargo (builds `bench/crud/axum`)
- Python 3.13 + `uv` (sets up `bench/crud/fastapi`)

## Local Setup

```sh
git clone https://github.com/ashfromsky/bloodyfast.git
cd bloodyfast
blood pkg fetch
./scripts/sync-blood.sh v0.0.25
sh ./scripts/install-hooks.sh
```

- `./scripts/sync-blood.sh` populates `.reference/blood/` (local reference source for `pkg/http`, `std/json`, and `std/meta`) and refreshes `.agents/skills/blood/`.
- `install-hooks.sh` enables `.githooks/pre-push`, which runs `./scripts/check.sh` and `./scripts/bench.sh` before pushing.

## Verification Commands

```sh
./scripts/check.sh
./scripts/bench.sh
```

For fast inner loops while editing:

```sh
blood check
blood test -k <test_name_substring>
```

Never claim a check passed without executing it and checking the exit code.

## Project Conventions

Read [`AGENTS.md`](AGENTS.md) and [`docs/fastapi-parity.md`](docs/fastapi-parity.md) before making non-trivial changes. The core rules are:

1. **Idiomatic Blood, thin layer over `pkg/http`:** Do not rewrite HTTP routing, server IO, CORS evaluation, or JSON codecs that `pkg/http` / `std` already provide.
2. **Flat `namespace bloodyfast` + unidirectional dependencies:**
   - Types & errors → no dependency on routing or `FastApi`.
   - Pure generators (`src/openapi/`, `src/docs.blood`) → transform contracts/configs into JSON/HTML without depending on `http.App` or `FastApi`.
   - Standalone `http.App` layers (`src/cors.blood`, `src/errors.blood`, `src/logging.blood`, `src/validation_layer.blood`, `bloodyfast.App`) → usable independently via `provide { ... }`.
   - Thin facade (`src/app.blood`, `FastApi`) → composes grouped config structs (`OpenApiConfig`, `DocsConfig`, etc.) rather than duplicating fields.
3. **Fold by feature:** Keep small focused features in `src/<feature>.blood`; split into `src/<feature>/*.blood` once a feature spans 3+ files or grows past ~300–350 lines.
4. **In-memory tests only:** Write sibling `*_tests.blood` files using `bloodyfast.TestClient` or `http.call_req` + `http.TestReq` (or `http.Call.Loopback`). Do not open real sockets in unit tests.
5. **Update benchmarks & acceptance tasks:** Any new or changed feature must update:
   - `benchmarks/reference_api.blood` (canonical usage example)
   - `benchmarks/app_bench.blood` (deterministic FNV-1a checksum benchmark)
   - `benchmarks/tasks_tests.blood` and `benchmarks/TASKS.md`
   - `docs/fastapi-parity.md`
   Only update `benchmarks/sums.tsv` when serialized output changes intentionally.

## Branches, Commits & Pull Requests

- Branch from `main` using a conventional prefix: `feat/<slug>`, `fix/<slug>`, `docs/<slug>`, `refactor/<slug>`, or `chore/<slug>`.
- Use [Conventional Commits](https://www.conventionalcommits.org/) (`feat(scope): ...`, `fix(scope): ...`, `docs: ...`, `chore: ...`).
- Keep commits atomic and under ~300 changed lines where practical (`git diff --cached --stat`).
- Open a pull request against `main` using the PR template; CI runs `./scripts/check.sh` and `./scripts/bench.sh` on every push and PR.

## Reporting Bugs & Requesting Features

- Check existing issues and [`docs/fastapi-parity.md`](docs/fastapi-parity.md) first.
- Use the [Bug Report](.github/ISSUE_TEMPLATE/bug_report.md) or [Feature Request](.github/ISSUE_TEMPLATE/feature_request.md) templates.
- For security vulnerabilities, see [`SECURITY.md`](SECURITY.md) instead of opening a public issue.

## Code of Conduct

All contributors are expected to follow [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md).
