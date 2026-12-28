---
paths:
  - "test/**"
---

# Testing rules

> Loaded automatically by Claude Code when a file matching `paths` is opened. Other agents: open it from CLAUDE.md's Rules Index.
> Repository contract-test rules live in `database.md`; stat-literal finder pitfalls live in `statistics.md`.

### Notifier tests
Use `ProviderContainer` with `overrides`. Never instantiate notifiers directly. Use `ProviderScope` with `overrides` for widget tests.
