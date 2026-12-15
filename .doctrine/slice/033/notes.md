# Notes SL-033: Event stream: external programs subscribe to WM events over the control socket

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design review: where it stands

Two passes, both concluded: RV-176, and RV-177, which the user asked for because
nobody independent had read RV-176's repairs. RV-177's last reader found nothing in
the final text. The user accepted the design on 2026-12-15, and it is locked.

Reading cannot settle two things, which stay with the delivery phase:

- the thread timing: its server tests;
- the keyboard after an unlock in a live session (ISS-039): the check by hand.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-15 · design locked, plan next · 91e189eb

### Produced

- RV-177 — second design review pass
- DEC-305 — focus while the session is locked

### Learned

- mem.fact.river.layer-focus-kind-only — why the layer slot is never cleared by orrery

### Open

- ISS-039 — focus is not sent again after an unlock; the check by hand covers it
- IMP-156, IMP-159 — follow-ups outside the slice
