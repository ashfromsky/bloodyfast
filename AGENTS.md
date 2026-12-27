# AGENTS.md

Operational contract for AI coding agents working in `bloodyfast`.
`bloodyfast` is a lightweight FastAPI-like layer on top of Blood's official `pkg/http`.

## Target Version & Single Source of Truth

- **Target Blood compiler:** `v0.0.25` (installed in `~/.blood/bin/blood`).
- **DO NOT duplicate Blood syntax rules here.** The single sources of truth are:
  1. `.agents/skills/blood/SKILL.md` (plus `.agents/skills/blood/references/` and `examples/`)
  2. `blood guide [topic]` (`blood guide list` for all topics)
  3. `.reference/blood/` — local shallow clone of `anomalyco/blood` at tag `v0.0.25` (gitignored; sync via `scripts/sync-blood.sh`). Check `.reference/blood/pkg/http/`, `.reference/blood/std/json/`, and `.reference/blood/std/meta/`.

## Default Blood Skill & Reference Routing

Use these sources **by default** — load only what matches the current task, never guess syntax or APIs from Rust/Zig/Swift/Go:

| Situation / Task | Read or Run First |
| --- | --- |
| Before writing or editing any `.blood` file | `.agents/skills/blood/SKILL.md` |
| Syntax, visibility, ownership, types, control flow, `needs`/`fails`/`provide`, services/layers, closures, derives, traits, patterns, text/bytes, numbers, tests | `.agents/skills/blood/references/language.md` |
| Any compiler, loader, or `--json` diagnostic code (`convention_mismatch`, `type_mismatch`, `unbound_name`, `callee_facts`, `no_project`, `workspace_refused`, etc.) | `.agents/skills/blood/references/errors.md` |
| Unexpected runtime trap, silent clone, ownership/visibility surprise, scanner quirk, CLI refusal, or missing feature | `.agents/skills/blood/references/traps.md` |
| Working idiomatic Blood examples (`idioms`, `bytes`, `byte_keys`, `defer`, `concurrency`, `memfs`, `ints`, `io`, `filter`, `tour`, `top3`, `par_bytes_tests`, `cli/main`, `kqueue_server`, `smoke`) | `.agents/skills/blood/examples/` |
| `package.blood`, deps, `caps`, `grants`, workspaces | `blood guide packages` |
| `needs` / `fails` / `provide`, `try`/`catch`, `?`/`??`, `defer`/`errdefer` | `blood guide effects` |
| Borrows, `mut`/`move`, linear types, 24B buffers, views, clone ladder | `blood guide ownership` |
| `Bytes`, `[u8]`, `str` vs `Vec<u8>`, UTF-8 | `blood guide bytes` |
| `test` blocks, `assert`, `MemFs`, `TempDir`, seeds, fuzzing | `blood guide testing` |
| Idioms, layout, naming, perf, concurrency, FFI, compiler upgrades | `blood guide style` / `naming` / `perf` / `concurrency` / `ffi` / `upgrading` |
| Exact `std` / `pkg/http` signatures & behavior | `blood show --sig <sym>`, `blood show --docs <sym>`, `blood map --sig <path>` |
| Real `@derive(http.Api)`, `ApiContract`, `ApiTable`, `App`, `CorsConfig`, `ProblemDetails`, `std.JsonSchema` internals | `.reference/blood/pkg/http/app/`, `.reference/blood/pkg/http/internal/api.blood`, `.reference/blood/std/json/`, `.reference/blood/std/meta/` |

## Critical Blood Rules

1. **NEVER guess Blood syntax or stdlib APIs** by analogy with Rust, Zig, Swift, or Go.
2. **Before writing or editing any `.blood` code:**
   - Follow the routing table above (always start from `.agents/skills/blood/SKILL.md` if not yet loaded in context).
   - Verify exact APIs in `.reference/blood/pkg/http/` and `.reference/blood/std/json/` or via `blood show --sig`.
   - Verify compiler version with `blood --version` if toolchain behavior looks surprising.
3. **Write idiomatic Blood:** explicit `needs { ... }` / `fails { ... }`, `provide` for dependency injection in tests, refinement types (`where`) where validation fits, `@derive(Copy)` where flagged by `blood lint`.
4. **No symlinks in package root:** `blood check` rejects symlinks (keep `CLAUDE.md` as a regular file importing `@AGENTS.md`).

## Project Layout & Commands

- **Manifest:** `package.blood` (locked in `package.lock`; update deps via `blood pkg add/remove/lock`).
- **Sources:** `src/` (`namespace bloodyfast`).
- **Tests:** sibling `*_tests.blood` files under `src/`.
- **Scripts:**
  - `./scripts/check.sh` — runs `blood --version`, `blood check`, `blood lint`, and `blood test`.
  - `./scripts/sync-blood.sh [vX.Y.Z]` — updates `.reference/blood` and re-vendors `.agents/skills/blood/`.
- **Direct CLI commands:**
  - Check: `blood check`
  - Lint: `blood lint`
  - Test: `blood test` (inner loop: `blood test -k <name>`)
  - Guide: `blood guide [topic]`
  - Inspect: `blood map --sig <path>` / `blood show --docs <sym>`

## Architectural Invariants

- **Thin layer over `pkg/http`:** Do not rewrite the HTTP server, router, CORS evaluation, or JSON codec. Reuse `http.App`, `http.ApiTable`, `http.ApiContract`, `http.CorsConfig`, `http.ProblemDetails`, `http.ProblemPolicy`, `http.Response.html`, `std.Json`, and `std.JsonSchema`.
- **Default error format:** RFC 9457 (`application/problem+json`) matching `@derive(http.Api)`. Use `http.ProblemPolicy.Redact` as the fail-closed default for `5xx`.
- **Default docs UI:** **Scalar** (OpenAPI 3.1). Keep config extensible for Swagger UI later without adding dead code now.
- **In-memory HTTP tests only:** Test all endpoints and middleware via `provide { ..., http.Call.Loopback }` or `http.call` / `http.TestReq` with zero real sockets.
- **No stubs or speculative code:** Every feature must compile cleanly and pass `blood check`, `blood lint`, and `blood test`. No fake tests, no skipped assertions, no unused "future-proof" scaffolding.

## Workflow & Safety

- Check `git status` before editing; preserve unrelated user changes.
- Fix root causes, keep diffs minimal, update all affected callers and tests.
- Never run `git push`, `git reset --hard`, destructive `git clean`, or history rewrites without explicit user approval.
- Never hardcode, print, or log secrets/keys/tokens/PII.
- Never claim checks passed without executing them and inspecting exit codes/output.
- Keep final reports concise: changed files, exact commands run with pass/fail, skipped/unverified items, remaining risks.
