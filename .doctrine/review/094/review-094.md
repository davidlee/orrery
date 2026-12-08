# Review RV-094 — code-review of IMP-109

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

**Subject.** IMP-109: a floating window moves under `Super+MouseLeft`
(`drag-under-pointer`), the press that grabs takes the window's focus, and a
moved box is read back through the visibility clamp. Code under review is the
delta of three commits on top of `0a2227a2-`: `src/model/plan.lisp`
(`clamped-tile`, `moved-box`, `plan-box`), `src/model/tree.lisp`
(`floating-input-entry`), `src/model/drag.lisp` (the `:move` kind and the
per-kind premise), `src/wm/drag.lisp` (`site-kind`, `start-drag`, `move-float`,
`drag-step-live`), `src/commands/commands.lisp` (the command and its binding),
`src/packages.lisp` (exports), `t/drag-session.lisp`, `t/fixtures/drags.lisp`.
Roughly 150 net lines of production code.

**Depth.** Ad-hoc, single-round pass over a hot delta: the full ledger process,
one raise per verified pathology, no re-litigation of SL-012/SL-016's accepted
design except where this delta makes it false.

**Lines of attack.**

1. *The drag's premises.* A move rewrites the very input a drag used to be
   judged by, and the grab now writes focus — a second input. Which premise
   each kind holds, and whether the split is stated once or twice.
2. *Focus on a claiming press.* river reports `window_interaction` only for
   presses no binding claims, so the binding must focus. Does the press focus
   exactly once, on every path, including the paths where no drag follows?
3. *The box.* A float's stored box, the clamped tile drawn, and the box written
   back are three different things. Does a step lose the float, drift it, or
   leave a blind zone?
4. *Layering.* The decisions must stay in L1 (`src/model`), the WM layer holds
   state and sends. Watch for L1 reaching into WM, or geometry recomputed in two
   places.
5. *The exported surface and the tests.* New `orrery` exports should be what
   another layer uses; new tests should pin behaviour the change could regress,
   not the implementation that delivered it.
6. *Governance drift.* SL-012's design is the accepted pointer design; a delta
   that changes the plan a drag carries, the kinds a drag has, or the name of a
   binding must leave that design true or amend it.

## Reconciliation Outcome

Direct edits to SL-012's per-slice artefacts (design refresh; no REV — the
engine refuses `design adopt` on a locked run and directs a direct edit at
reconcile):

- **F-1** — § The drag session (the `drag` struct listing, and the paragraph on
  what the slot holds) and § The pointer target (§ *Why the hit reads the stored
  plan*, the "Where each use reads the plan" table, the hit-test tie-break) now
  state the two rules separately: the hit test reads the rendered plan; the drag
  keeps `(fresh-plan wm cell)`, evaluated after the press takes focus, with the
  liveness reason given once. DEC-128 got a matching note, since its choice is
  about the hit test and stays true.
- **F-2** — `drag-swap` → `drag-under-pointer` throughout (context and sequence
  diagrams, lifecycle, Start, the bindings block, code impact, headless
  verification, and the scope doc `slice-012.md`); kinds are `:resize`, `:swap`
  or `:move`; Start gains *The site gives the kind* and *A `:move` step*; the
  press-focus rule is stated in Start (*The press takes the focus*) and in the
  new § Click focus and take-focus subsection *The press over a window*; §
  Boundaries carries one amendment line naming all three, plus the DEC-032 row
  in § Governing rules.
