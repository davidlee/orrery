# Notes SL-018: Move a container, with every window in it, to another context

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · ready (plan reviewed; PHASE-01 next) · 81b15f29

### Produced
- Design locked, run revision 47; RV-078 concluded, severe findings routed (5bed4a0c)
- Plan: PHASE-01, 02, 05, 03, 04 in that order; commitment ledger 169 rows (2891f083..81b15f29)
- RV-079 (commitments), RV-080 (sequencing) — plan reviews, concluded
- Phase tracking materialised; slice status ready
- `.doctrine` changes committed promptly, separately; no code yet; gate not run (nothing to run)

### Learned
- mem.pattern.doctrine.route-severe-findings-before-verify — route blocker/major findings at dispose time or the design lock refuses
- planning re-grep: `cell-holds-p` in design.md is `cell-holds-window-p` (variances C-063, C-123 in commitment-ledger.toml)

### Open
- PHASE-02 gated on SL-017 PHASE-07 (variance on C-016); slices serialise on shared files
- design.md § Code impact "For reconcile" list (REQ-014, DEC-084, DEC-073/158, DEC-214, DEC-096/153, SPEC-002) — owed at /reconcile
