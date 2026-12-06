# Notes SL-013: Fullscreen and maximised: remembered per-window marks, shown while focused

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-06 · plan (design locked, run revision 65) · c32122bd

### Produced

- design.md (nine sections), locked at run revision 65
- DEC-135 to DEC-138, DEC-140 to DEC-157 (DEC-139 superseded by DEC-141;
  DEC-157 amends DEC-142/143/148/150: two-dimension marks)
- RV-054: first design review pass, concluded; F-1 to F-17 verified
- RV-055: fresh-eyes review by two pi threads (Codex out of credits);
  F-1 to F-23 verified; the lock's disposition is `waived`, citing RV-055,
  because RV-054 was stale
- IMP-075: plans are evaluated from the primary seat only
- commits: c32122bd (RV-055, DEC-157, design revision); the lock, the move
  to plan and this harvest are committed together after it

### Learned

- RV-054 F-6 and F-1: research rows R-2 and R-1 were wrong or incomplete.
- River facts the design rests on, read in ~/.local/src/river and not visible
  to a pi sandbox: WindowManager.zig:561 (fullscreen only while not hidden);
  Window.zig:831 (manage state applied whole); Window.zig:974 (fullscreen
  decorations clipped); Window.zig:581-601 with :80-94 (a window's requested
  state resets when the WM goes away).
- mem.fact.doctrine.design-apply-acceptance-records-design-accepted — a
  top-level acceptance in design apply records design-accepted.

### Open

- Design open points (design.md, last section): no fullscreen special case in
  arrange and render; the ring skip that river's clip makes redundant.
- Ordering with SL-012: whichever lands second moves pointer hit-testing to
  cell-plan.
- RV-055 F-14: a live REPL flip of *client-maximize* leaves a set flag; stated
  as a known limit, not changed (it would reverse a DEC-150 consequence).
