# Notes SL-057: Install without Nix: a standalone orrery on stock river, packaged for Arch

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-29 · plan · 2f88bc78

### Produced
- SL-057 design locked at revision 57. RV-317 concluded at 332a6620.
  All eleven verifications cover design text only.
- DEC-508 through DEC-516. IMP-264 and IMP-268 captured separately.

### Learned
- DEC-512, DEC-513 — readiness, restart limits and hook ownership.
- DEC-514 — compositor lock confirmation and delayed fallback.
- DEC-515 — separate installed executable and source suite evidence.

### Open
- RV-317 requires five explicit phase criteria before implementation. The ledger
  marked these verified early. Carry the following obligations into the plan
  and retain a reference to each finding alongside the criterion.
  - F-1 probe — children ignoring TERM must be killed and reaped.
  - F-2 probe — signal the outer launcher during retry and observe River end.
  - F-3 probe — drop the supervisor connection with stderr held open and
    require return to the greeter.
  - F-5 probe — delay lock confirmation across fallback and check both
    deadlines, launch count and warning cancellation against DEC-514.
  - F-6 control — substitute a source process or wrapper for the installed
    image and observe the executable identity check reject it.
- PRD-003 OQ-5 and governing text reconciliation listed in Code impact. Guest checks remain implementation evidence.
