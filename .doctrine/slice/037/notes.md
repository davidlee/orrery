# Notes SL-037: Camera animation: ease the scrolling camera through a pure motion layer

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Drafting

The leads read from the code on 2026-12-16 are answered in the design: what
render records (sec-2, sec-4), the shift and the single tier reader (sec-3), the
drag paths (sec-5), the ticker's loop and lifecycle (sec-6).

- The model part (`strip-after`, `frame-plan`) was run against the real model
  code as a throwaway prototype; sec-2 and sec-8 quote its numbers.
- Two pi surveys fed sec-3, sec-4 and sec-8: readers of the tiers, chrome redraws
  under a shift, and existing tests at risk. By reading only; no suite was run.
- `t/fixtures/plans.lisp` defines `strip-plan`, so the new record is
  `drawn-strip`: a `strip` struct would clash with it.

The `design-accepted` act recorded before any design existed went stale when the
first section was declared. The user's acceptance is still to be asked for.

### For review

Drafter's choices, not covered by the user's decisions:

- sec-4: motion state is a record on the WM, replaced by each render, not a slot
  of the cell. The slice scope still names `src/wm/cell.lisp`; fix it at the
  run's `review.scope` step.
- sec-3: `cell-tiers` reads the frame plan for every reader, `arrange` included.
- sec-2: a motion is live while its offset is not 0, so it ends when the offset
  rounds to 0, a little before its duration is over.
- sec-6: the ticker's first request goes out at once, at the cost of one nearly
  motionless frame per slide.
- sec-6: the saver and the subscribers move to a shared `make-reporting-thread`.

The WM half has now been run, with the repair of RV-213's F-1 in it, as a throwaway patch over 615f3c89
(`research/raw/rv213-prototype.patch`, gitignored): `advance-strips`, the drag
refusal, the ticker and its closing. Both suites passed with the slide on by
default. On a headless river 12 slides ticked every 16 to 17 ms, rested at about
168 ms, and sent nothing after; the thread ended at `stop`. The patch leaves out
`make-reporting-thread`, the `settle-drags` change and the wording of the warning.

Checked in river's source (`WindowManager.zig`, `Seat.zig`, dba7e0e): a render
follows every manage before the next one, and river holds input back during a
sequence, then hit-tests it against the scene just rendered. So a press is read
at the offset it was made at.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-16 · reviewing · bf6504f1

### Produced
- Inquiry done, the slice scope rewritten to match, design drafted and in review.
  No source changed, so no gate was run.
- RV-213 — two pi reviews; F-1 and F-3 to F-6 repaired in the design, and verified
  by the agent that repaired them, not by a fresh reviewer
- DEC-339 amended: a scroll caused by releasing a tile drag is drawn at rest
- minted: ISS-046 — a swap press on a partly visible column at rest can swap on
  release; IMP-169 — refresh-rate cadence; IMP-170 — motion policy in the style

### Learned
- CHR-043 — what the wake sources cost and how even they are

### Open
- RV-213 F-2 — a far reorder (`demote`) briefly shows space past the strip's end.
  Put to the user, not answered. Recommended: accept it, state it in sec-2 and add
  a test. The alternative, limiting the offset, makes `demote` to the end jump as
  it does today, and closing the last column jump too.
- A final Codex pass on the design — suggested, not agreed; best after F-2
- DEC-327, DEC-329, DEC-330, DEC-332, DEC-334 — the first five answers, each
  with amendment notes
- DEC-337, DEC-338, DEC-339, DEC-340, DEC-341, DEC-342 — the answers that amend
  them
- ADR-002 — its list of shared state needs a revision at reconcile (DEC-341)
- SL-035, SL-036 — touch the same code; the plan settles the order
