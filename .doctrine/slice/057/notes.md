# Notes SL-057: Install without Nix: a standalone orrery on stock river, packaged for Arch

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-29 · reviewing · 6e956f20

### Produced
- SL-057 design revision 52, RV-317 concluded with eleven verified findings.
- DEC-508 through DEC-516. IMP-264 and IMP-268 captured separately.

### Learned
- DEC-512, DEC-513 — readiness, restart limits and hook ownership.
- DEC-514 — compositor lock confirmation and delayed fallback.
- DEC-515 — separate installed executable and source suite evidence.

### Open
- SL-057 awaits user acceptance before planning. Review the current design including the post-review timeout, asynchronous marker and default socket clarifications.
- PRD-003 OQ-5 and governing text reconciliation listed in Code impact. Guest checks remain implementation evidence.
