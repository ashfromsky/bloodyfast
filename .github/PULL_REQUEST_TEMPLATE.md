## Summary

<!-- Briefly describe what this PR changes and why. -->

## Related Issues / Parity Items

- Parity matrix item (`docs/fastapi-parity.md`): <!-- e.g. Section 4 — Bearer auth, or N/A -->
- Acceptance task (`benchmarks/TASKS.md`): <!-- e.g. T10, or N/A -->

## Changes

- [ ] Code changes scoped to a single logical unit (target ≤ ~300 LOC per commit)
- [ ] Follows flat `namespace bloodyfast` + unidirectional dependency rules (`AGENTS.md`)
- [ ] Updated `benchmarks/reference_api.blood`, `benchmarks/app_bench.blood`, and `benchmarks/tasks_tests.blood` (if behavior/API changed)
- [ ] Updated `benchmarks/sums.tsv` **only** if serialized output changed intentionally
- [ ] Updated `docs/fastapi-parity.md` / `README.md` / `CHANGELOG.md` (if applicable)

## Verification

Paste the summary output of the checks you ran:

- [ ] `./scripts/check.sh` (`blood check`, `blood lint`, `blood test`)
- [ ] `./scripts/bench.sh` (`blood bench benchmarks --sums benchmarks/sums.tsv`)
- [ ] Skipped checks / remaining risks: <!-- list any or "None" -->
