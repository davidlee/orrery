# Notes SL-037: Camera animation: ease the scrolling camera through a pure motion layer

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Leads for drafting

Read from the code on 2026-12-16. Proposals, not decisions. The design owes an
answer to each.

- **What render must record per cell.** DEC-337, DEC-338 and DEC-340 together need
  the plan last drawn, the offset drawn, and whether the tiles were drawn.
  `wm-rendered-layers` (`src/wm/wm.lisp`) already answers the last. The held
  window's drawn x is its x in the plan last drawn plus the offset drawn.
- **The frame plan's shift.** `moved-plan` (`src/model/plan.lisp`) already moves
  tiles, container entries and bars, but every entry: at that step no float is in
  the plan. The stored plan has floats after it, so the shift must pick by
  `plan-layer`.
- **Where the frame plan enters.** `wm-tiers` serves render, the pointer and
  `arrange`. `arrange` reads sizes and zooms only, which a shift leaves alone.
  Commands also read it. Decide between one tier reader and two.
- **The drag plan.** `grab-site` takes a fresh plan after the press focuses.
  DEC-339 refuses tile drags mid-scroll, so that plan is the drawn one except for
  the press that scrolls a strip at rest (ISS-046).
- **`drag-start-site` is also the click path.** The refusal must still reach
  `click-focus`, as DEC-339 asks.
- **The ticker's loop.** `handoff-wait` leaves the value in place and answers at
  once while the slot is full, so it serves as both the sleep and the check.
  Deadlines must be absolute, as in the CHR-043 probe. A WM that stops while the
  strip moves must still end the thread: see `stop` and `run` in
  `src/session/session.lisp`, and how `main.lisp` stops the saver.
- **Reproductions.** `research/raw/camera-motion-probe.lisp` (gitignored) holds
  the model-level runs cited by DEC-337, DEC-339 and DEC-342.

The run holds a `design-accepted` act recorded before any design existed. It is
not the user's acceptance of the design. Ask again at review.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-16 · drafting · pyvwupvkruxo

### Produced
- Inquiry done, design in drafting; the slice scope rewritten to match. No source
  changed, so no gate was run.
- minted: ISS-046 — a swap press on a partly visible column at rest can swap on
  release; IMP-169 — refresh-rate cadence; IMP-170 — motion policy in the style

### Learned
- CHR-043 — what the wake sources cost and how even they are

### Open
- DEC-327, DEC-329, DEC-330, DEC-332, DEC-334 — the first five answers, each
  with amendment notes
- DEC-337, DEC-338, DEC-339, DEC-340, DEC-341, DEC-342 — the answers that amend
  them
- ADR-002 — its list of shared state needs a revision at reconcile (DEC-341)
- SL-035, SL-036 — touch the same code; the plan settles the order
