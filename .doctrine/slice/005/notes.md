# Notes SL-005: Chrome: borders, gaps, server-side decorations and tab bars

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Scoping session (2026-12-04)

- Origin: an off-the-books prototype in jj workspace `render-proto`
  (`.worktrees/render-proto`, change `nzkprmmm`). Its code, core-hook patch
  and screenshots are copied into IDE-001 `prototype/`. The workspace is
  disposable; IDE-001 holds everything worth keeping. It still carries the
  `*render-extras*` hook and `proto/`; never merge it.
- Prior art: gliver and umbriel surveys in IDE-001 `survey/`, verified
  comparison table in IDE-001's body. umbriel's model is the reference
  (layout reserves chrome space; reconciler after arrange; label cache).
- Research round done (`research/research.md`, gitignored). Cross-thread
  findings 2–7 are the design agenda.
- Infra done: flake.nix has `cairo` in `nativeLibs` and `FONTCONFIG_FILE`
  pinning Hasklug (placeholder tab font).
- Governance still owed, at design / reconcile: ADR-004 §2 (`overlay` row:
  reserved strip) and §6 + CPT-004 (plan shape); a "not yet" note on DEC-025
  (its draw-the-hint trigger fires); a note on IDE-004 (markers still
  deferred).
- Sequencing: needs SL-004 (design locked, ideally landed) before `/design`.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-04 · proposed (scoped, research done) · d5eef78

### Produced
- SL-005 scoped; OQ-1, OQ-2, OQ-3, OQ-5 answered (commits 9df77e9, d5eef78)
- IDE-001 broadened: prototype, prior-art surveys (commits 3825aff, 90fecb1, 0f44adc)
- minted: IMP-029 — stable container ids, deferred
- REV-002 — PRD-001 amended: tabbed containers and window chrome in scope (d5eef78)
- flake: cairo + Hasklug fonts.conf (f341208), string fix for dev-envs (3f2f27f)

### Learned
- mem.fact.river.hide-keeps-size — hide is rendering-only; hidden tabs keep size
- mem.pattern.cffi.binding-footguns — ftruncate, :double, defstruct constructor
- mem.fact.flake.dev-envs-env-strings — devEnv env values must be strings

### Open
- DEC-033 — overlay draws the tab bar
- DEC-034 — hidden overlay tabs stay mapped
- SL-005 OQ-4 — bar placement when the active child is a container
- IMP-029 — stable container ids (deferred)
