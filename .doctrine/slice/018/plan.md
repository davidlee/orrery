# Implementation Plan SL-018: Move a container, with every window in it, to another context

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The design (locked, run revision 47) follows ADR-003's layers: pure decisions
in `src/model/`, one applier in the WM, the commands on top. The plan builds
them bottom-up, one layer per phase, so each phase tests its own layer with
pure or WM-without-river tests. Only the last phase needs river.

```
 model (pure)            WM                            commands                 integration
 ────────────            ──                            ────────                 ───────────
 01 remove-item ──────►  02 edited-tree,            ─► 03 item-to-adjacent,  ─► 04 headless case,
    recent-first            store-edited-trees,           move-item, carry-item,   all gates
    arrived-selection       expect-departure,             outline-arrived
                            forget-cell-windows,
                            move-container-to-context
                              ▲
        SL-017 PHASE-07 ──────┘  (edits cell.lisp and context.lisp)
```

## Sequencing & Rationale

- **01: the model.** Every later phase calls something here: the move
  orders arrivals by `recent-first`, the carry outlines by
  `arrived-selection`, and the rename of `remove-window` to `remove-item`
  touches the tree's callers. These are pure functions with tree-literal
  tests, so the phase is small and needs nothing from SL-017.
- **02: the move.** The whole of the design's hard part: the step order that
  keeps every intermediate state valid, and the two fault tests that check
  it. It is the only phase that edits `src/wm/cell.lisp` and
  `src/wm/context.lisp`, which SL-017's PHASE-07 (applying a restore) also
  edits. So it waits for that phase, not for the whole of SL-017, and
  re-reads the functions it relies on before starting. Its late-fault test
  uses SL-017's restart codec, which already exists.
- **03: the commands.** Thin wiring over 02, plus the outline after carry
  and the refused-move guard. Separate from 02 so each phase's tests read
  one layer: 02 calls the WM function directly, 03 runs the commands.
- **04: headless and gates.** The one thing unit tests cannot show: river
  hides and shows the right windows. Kept apart because it needs the
  integration harness and runs the full gate set.

01 and the SL-017 wait are independent, so 01 can run while SL-017 is still
executing. 03 needs 02. Nothing here is parallel within the slice.

## Notes

- Commitment ledger: `commitment-ledger.toml` beside this file.
- RV-078 (the design review) routed no finding to `demonstrate`, `probe` or
  `control`, so no criterion transcribes a review obligation.
- The design names `cell-holds-p`; the tree's function is
  `cell-holds-window-p`. The plan uses the tree's name; recorded as a
  realisation variance.
- SL-017 runs in the same working copy. Each phase's entry criteria check
  that no other session has uncommitted edits to its files; commits go by
  explicit path.
