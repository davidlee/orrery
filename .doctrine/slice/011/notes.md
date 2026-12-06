# Notes SL-011: Control socket and orrery CLI: commands and picker queries over JSON lines

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-06 · design (not started) · 40ea4ab7

### Produced
- SL-011 scope (`slice-011.md`); research round 1 (`research/research.md`, gitignored; raw threads in `research/raw/`).
- QUE-002 answered (originates); IMP-056, IMP-060 started.

### Learned
- mem.fact.orrery.layer-shell-startup-race (from the IMP-062 live check, same session).

### Open
- Design inputs from research § Cross-thread findings 1-4: exposure table and its layer; `action` wire word vs PRD-002; typed designators for the picker round trip; CLI form.
- Revision candidates: REQ-020, REQ-027 AC3, PRD-002, DEC-090, SPEC-001, PRD-001 OQ-6 (research § Thread 1).
- RSK-007: socket is a second live channel during lock.
