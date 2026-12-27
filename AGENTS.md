# AGENTS.md

Operational contract for AI coding agents working in `bloodyfast`.
`bloodyfast` uses **original FastAPI as a behavioral specification**, implemented idiomatically on Blood over `pkg/http`, `std.Json`, `std.JsonSchema`, `where` refinement types, and `needs`/`provide` — without porting Python runtime scaffolding.

## Target Version & Single Sources of Truth

- **Target Blood compiler:** `v0.0.25` (installed in `~/.blood/bin/blood`).
- **Blood SSOT (do NOT duplicate Blood syntax here):**
  1. `.agents/skills/blood/SKILL.md` (plus `.agents/skills/blood/references/` and `examples/`)
  2. `blood guide [topic]` (`blood guide list` for all topics)
  3. `.reference/blood/` — local shallow clone of `anomalyco/blood` at tag `v0.0.25` (gitignored; sync via `./scripts/sync-blood.sh`). Check `.reference/blood/pkg/http/`, `.reference/blood/std/json/`, and `.reference/blood/std/meta/`.
- **FastAPI behavioral spec SSOT:**
  - `.reference/fastapi/` — local shallow clone of `fastapi/fastapi` (`--depth 1`, gitignored). Port public UX, OpenAPI 3.1 contracts, validation/error semantics, and test cases from `.reference/fastapi/tests/` — **not** Python internals line-by-line.
- **Parity matrix:** `docs/fastapi-parity.md` tracks feature scope, FastAPI reference tests, Blood implementation strategy, and current status.

## Default Blood Skill & Reference Routing

Load only what matches the current task — never guess Blood syntax or APIs by analogy with Rust, Zig, Swift, Go, or Python:

| Situation / Task | Read or Run First |
| --- | --- |
| Before writing or editing any `.blood` file | `.agents/skills/blood/SKILL.md` |
| Syntax, visibility, ownership, types, control flow, `needs`/`fails`/`provide`, services/layers, closures, derives, traits, patterns, text/bytes, numbers, tests | `.agents/skills/blood/references/language.md` |
| Compiler, loader, or `--json` diagnostic code | `.agents/skills/blood/references/errors.md` |
| Unexpected runtime trap, silent clone, ownership/visibility surprise, CLI refusal, or missing feature | `.agents/skills/blood/references/traps.md` |
| Working idiomatic Blood examples | `.agents/skills/blood/examples/` |
| `package.blood`, deps, `caps`, `grants`, workspaces | `blood guide packages` |
| `needs` / `fails` / `provide`, `try`/`catch`, `?`/`??`, `defer`/`errdefer` | `blood guide effects` |
| Borrows, `mut`/`move`, linear types, views, clone ladder | `blood guide ownership` |
| `Bytes`, `[u8]`, `str` vs `Vec<u8>`, UTF-8 | `blood guide bytes` |
| `test` blocks, `assert`, `MemFs`, `TempDir`, seeds, fuzzing | `blood guide testing` |
| Idioms, layout, naming, perf, concurrency, FFI, upgrades | `blood guide style` / `naming` / `perf` / `concurrency` / `ffi` / `upgrading` |
| Exact `std` / `pkg/http` signatures & behavior | `blood show --sig <sym>`, `blood show --docs <sym>`, `blood map --sig <path>` |
| Real `@derive(http.Api)`, `ApiContract`, `ApiTable`, `App`, `CorsConfig`, `ProblemDetails`, `std.JsonSchema` internals | `.reference/blood/pkg/http/app/`, `.reference/blood/pkg/http/internal/api.blood`, `.reference/blood/std/json/`, `.reference/blood/std/meta/` |

## Critical Blood Rules

1. **NEVER guess Blood syntax or stdlib APIs** by analogy with Rust, Zig, Swift, Go, or Python.
2. **Before writing or editing any `.blood` code:** load `.agents/skills/blood/SKILL.md` if not yet in context and verify exact APIs in `.reference/blood/` or via `blood show --sig`.
3. **Write idiomatic Blood:** explicit `needs { ... }` / `fails { ... }`, `provide` for dependency injection, refinement types (`where`) where validation fits, `@derive(Copy)` where flagged by `blood lint`.
4. **Keep `CLAUDE.md` as a regular file importing `@AGENTS.md`** (avoid package-root symlinks for loader/tool safety).

## Project Layout & Commands

- **Manifest:** `package.blood` (locked in `package.lock`; update deps via `blood pkg add/remove/lock`).
- **Sources:** `src/` (`namespace bloodyfast`, including subfolders such as `src/openapi/`).
- **Tests:** sibling `*_tests.blood` files under `src/`.
- **Benchmarks & test tasks:** `benchmarks/` (`bloodyfast_benchmarks` workspace member) — canonical reference API (`reference_api.blood`), benchmarks (`app_bench.blood`), golden checksums (`sums.tsv`), executable acceptance tasks (`tasks_tests.blood`), and task catalog (`TASKS.md`).
- **Docs:** `docs/fastapi-parity.md`.
- **Scripts:**
  - `./scripts/check.sh` — runs `blood --version`, `blood check`, `blood lint`, and `blood test` (includes `benchmarks/tasks_tests.blood`).
  - `./scripts/bench.sh` — runs `blood bench benchmarks --sums benchmarks/sums.tsv` and fails on any crash, assertion failure, or checksum mismatch.
  - `./scripts/install-hooks.sh` — enables `.githooks/pre-push` (`check.sh` + `bench.sh` before `git push`).
  - `./scripts/sync-blood.sh [vX.Y.Z]` — updates `.reference/blood` and re-vendors `.agents/skills/blood/`.
- **Direct CLI commands:** `blood check`, `blood lint`, `blood test` (inner loop: `blood test -k <name>`), `blood guide [topic]`, `blood map --sig <path>`, `blood show --docs <sym>`.

## Code Architecture Rule (MANDATORY for all new features)

Follow **flat `namespace bloodyfast` + vertical feature modules + unidirectional dependencies**:

1. **Single package & namespace:** Keep new modules under `src/` with `namespace bloodyfast` (no child `package.blood` unless introducing a real `caps`, FFI, or optional-dependency boundary).
2. **Fold by feature (3+ files → subfolder):** Keep a focused single-file feature at `src/<feature>.blood` (e.g. `src/docs.blood`, `src/errors.blood`). Once a feature spans 3+ files or grows past ~300–350 lines with distinct roles, split it into `src/<feature>/*.blood` (e.g. `src/openapi/{doc,schema,builder,json_helpers}.blood`), sharing internal helpers via `priv fn` rather than widening them to `pub`.
3. **Unidirectional dependency direction (no cycles):**
   - **Types & errors** (e.g. `errors.blood`, metadata DTOs) → no dependency on HTTP routing or `FastApi`.
   - **Pure generators** (`src/openapi/`, `src/docs.blood`) → transform contracts/configs into `std.json.Value` / `html.Html` with zero dependency on `http.App` or `FastApi`.
   - **Standalone `http.App` layers** (e.g. `src/middleware/{cors,logging,errors}.blood`, `bloodyfast.App`) → each feature is independently usable via `provide { ... }` without requiring `FastApi`.
   - **Extractors** (e.g. `src/extractors/{auth,pagination}.blood`) → reusable typed helpers over `http.Request` / `http.Query`.
   - **Thin facade** (`src/app.blood`, `FastApi`) → composes configs and prebuilt layers; do not copy domain logic or duplicate config fields into `FastApi`.
4. **Grouped configs, no god-struct:** Place feature settings in their own config struct (`OpenApiConfig`, `DocsConfig`, future `CorsConfig`/error policy structs) and embed that struct in `FastApi` instead of flattening dozens of fields onto `FastApi`. Reuse domain structs directly in `FastApi.openapi_doc` / builders without manual field-by-field copying.
5. **Progressive disclosure:** Every cross-cutting feature must work both standalone (direct layer/helper call) and out-of-the-box through `FastApi`. Do not port Python FastAPI runtime scaffolding (`APIRoute`, `Dependant`, custom DI solver).

## Architectural Invariants

- **Thin layer over `pkg/http`:** Do not rewrite the HTTP server, router, CORS evaluation, or JSON codec. Reuse `@derive(http.Api)`, `http.ApiContract`, `http.ApiTable`, `http.App` layers, `http.CorsConfig`, `http.ProblemDetails`, `http.ProblemPolicy`, `http.Response.html`, `std.Json`, `std.JsonSchema`, and `where` refinement types.
- **Docs out of the box:**
  - `GET /openapi.json` — OpenAPI `3.1.0` document with `components.schemas` and `$ref`.
  - `GET /docs` — **Swagger UI** by default, plus configurable **Scalar** option.
  - `GET /redoc` — **ReDoc**.
- **Error format:** RFC 9457 (`application/problem+json`) compatible with `@derive(http.Api)`, extended with a structured per-field validation error array (FastAPI `422` semantics). Use `http.ProblemPolicy.Redact` as the fail-closed default for `5xx`.
- **In-memory HTTP tests only:** Test all endpoints and middleware via `provide { ..., http.Call.Loopback }` or `http.call` / `http.call_req` + `http.TestReq` with zero real sockets.
- **No stubs or speculative code:** Every step must compile cleanly and pass `blood check`, `blood lint`, and `blood test`.

## Benchmarks & Test Tasks Rule (MANDATORY for all features)

`benchmarks/` is the **canonical reference implementation** showing idiomatic `bloodyfast` usage and acting as a CI release gate:

1. **Every new or changed feature must update benchmarks:** Extend `benchmarks/reference_api.blood` (when usage/API evolves) and add or extend a `pub fn bench_*(mut b: std.perf.Bencher) -> u64` in `benchmarks/app_bench.blood` with a deterministic FNV-1a checksum (`--sums` compatible; zero `needs`/`fails`, use `provide { ... }` inside the function).
2. **Every new or changed feature must update test tasks:** Add or update executable acceptance assertions in `benchmarks/tasks_tests.blood` and keep `benchmarks/TASKS.md` aligned with `docs/fastapi-parity.md`.
3. **Golden checksums are explicit:** Update `benchmarks/sums.tsv` only when changing behavior/output intentionally; never edit it to silence an unexpected regression.
4. **CI enforcement:** Both `./scripts/check.sh` and `./scripts/bench.sh` run on every push and pull request; failures block merging/CI green status.
## Workflow Pace, Branches & Commits

These rules apply to every task going forward:

- **New branch per task:** Before starting work on a new task, automatically create a separate branch from the up-to-date base branch using a conventional prefix: `feat/<short-slug>`, `fix/<short-slug>`, `docs/<short-slug>`, `refactor/<short-slug>`, or `chore/<short-slug>` (e.g., `feat/cors-middleware`, `docs/agents-and-readme`).
- **Autonomous atomic commits:** Commit independently as logical units of work finish, grouping changes by topic and kind (separate feature code from tests or docs whenever combining them would exceed the limit). Write commit messages in Conventional Commits format (`feat(scope): ...`, `fix(scope): ...`, `docs: ...`, `chore: ...`).
- **Hard 300-LOC commit limit:** Run `git diff --cached --stat` before every commit. If the staged diff exceeds ~300 lines of code, split it into multiple meaningful, compiling commits.
- **Pre-commit verification:** Every commit touching Blood code must pass `blood check` and `blood test` without errors.

## Workflow & Safety

- Check `git status` before editing; preserve unrelated user changes.
- Verify every change with `./scripts/check.sh && ./scripts/bench.sh` on Blood `v0.0.25`.
- Never run `git push`, `git reset --hard`, destructive `git clean`, or history rewrites without explicit user approval.
- Never hardcode, print, or log secrets/keys/tokens/PII.
- Never claim checks passed without executing them and inspecting exit codes/output.
- Keep final reports concise: changed files, exact commands run with pass/fail, skipped/unverified items, remaining risks.
