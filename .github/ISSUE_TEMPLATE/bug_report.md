---
name: Bug report
about: Report a bug, regression, or FastAPI parity mismatch in BloodyFast
title: "bug: "
labels: bug
---

## Summary

A clear and concise description of what happened vs. what you expected.

## Environment

- **BloodyFast commit / version:** <!-- e.g. main @ 2bf0fd4 / 0.1.0-alpha -->
- **Blood version (`blood --version`):** <!-- e.g. blood 0.0.25 -->
- **OS / Kernel:** <!-- e.g. Linux 7.3 x86_64 -->

## Minimal Reproduction

Prefer an in-memory `TestClient` or `http.call_req` snippet (no external sockets):

```blood
// paste minimal snippet here
```

## Actual Output / Error

```text
// paste diagnostic, response status/body, or test failure here
```

## Expected Behavior

Describe what should happen (and link the relevant FastAPI behavior/test if this is a parity issue).
