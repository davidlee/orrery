# Notes SL-032: Persist the shown pad: the pad slot and its flag survive a restart

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Review passes (2026-12-15, inquiry sufficiency)

Codex checked the map and draft against the current focus and restart code.
Quotient Pi `review` spent $0.0317 across two runs. The first hit its context
ceiling after reading whole files. The continuation confirmed that closing a
base window can leave a shown-pad occurrence at the history head while the
live keyboard stays in the base. DEC-296 needs an explicit choice between
the history heuristic and persisting the primary seat's pre-restart focus tier.

Pi missed that the draft already sets the active-cell pointer and changes the
headless assertion to `keyboard-focus`. That assertion checks the WM's choice.
The recording-window fixture can check key delivery through river in the same
restart test.

## Design review (2026-12-15)

RV-173, concluded. Both review points above were accepted: DEC-290 and DEC-296
now save whether the pad had the keyboard, and the headless test types a key.

Codex then raised F-5 to F-8 on revision 39. F-5, F-6 and F-8 are repaired.
F-7 is answered as no defect: the decoder already refuses a float with no box.

Codex verified F-5 to F-7 and contested F-8 once: the REQ-054 entry lacked the
workspace fallback. That is repaired and answered, not re-verified; the user
locked the design on that basis (run revision 45).

**Further pass:** none before planning. Whether river delivers the key to the
restored pad, and whether the headless comparison stays exact, is settled by
running the test.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-15 · plan (design locked, plan scaffolded empty) · 8b7b2e0a

### Produced

DEC-290, DEC-291, DEC-295, DEC-296; RV-173; CHR-041 (filed at inq-1)

### Learned

DEC-296 (the history head is not where the keyboard is); RV-173 F-6 (river keeps
its focus while no orrery runs)

### Open

RV-173 F-8 (answered, awaiting the raiser); CHR-041 (before the user reloads)
