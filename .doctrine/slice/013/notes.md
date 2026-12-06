# Notes SL-013: Fullscreen and maximised: remembered per-window marks, shown while focused

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-06 · design run, stage reviewing, revision 56 · 5dae59cf

### Produced

- design.md (nine sections), materialised from the run
- DEC-135 to DEC-138, DEC-140 to DEC-156 (DEC-139 superseded by DEC-141)
- RV-054: the design review pass, concluded; F-1 to F-17 disposed and verified
- IMP-075: plans are evaluated from the primary seat only

### Learned

- Research row R-2 (tests must read cell-plan) was unverified and wrong; see
  RV-054 F-6. The research's "five rebuild sites" (R-1) missed tree-group;
  see RV-054 F-1.
- River facts the design rests on, read in ~/.local/src/river and not visible
  to a pi sandbox: a window renders fullscreen only while not hidden
  (WindowManager.zig:561); a manage sequence's window state is applied as a
  whole (Window.zig:831); a fullscreen window's decorations are clipped to
  the output (Window.zig:974).

### Open

- The lock needs three acts from the user: section review, disposal of
  RV-054, acceptance of the design.
- `doctrine design show SL-013 --format status` reports RV-054 as STALE (the
  sections changed after the pass opened). Unknown whether a `conducted`
  disposal naming RV-054 is accepted; follow the engine's refusal if not.
- Design open points (design.md, last section): no fullscreen special case in
  arrange and render; the ring skip that river's clip makes redundant.
- Ordering with SL-012: whichever lands second moves pointer hit-testing to
  cell-plan.
