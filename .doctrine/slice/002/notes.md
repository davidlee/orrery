# Notes SL-002: Key bindings via river-xkb-bindings-v1

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-03 · design (not started) · 3305e823

### Produced
- Scope: slice-002.md (commit ceeebcb2)
- Research: research/research.md (gitignored; E1–E4 in research/raw/experiments.md)
- ISS-003: reloading a generated protocol system replaces orrery's handlers

### Learned
- mem.fact.wayland.protocol-reload-clobbers-handlers (E4)
- mem.fact.orrery.agent-shell-dev-env: run just/sbcl via `direnv exec .`
- research.md § Experiments: wtype drives headless river's virtual keyboard into xkb bindings (Q1 settled)

### Open
- slice-002.md Q2 (binding identity), Q4 (removed-seat binding objects); Q3 settled by protocol (research § Cross-thread findings)
- Unsettled: must a removed seat's binding objects be destroyed? (research § Cited facts — river_seat_v1)
