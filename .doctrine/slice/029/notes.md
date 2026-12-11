# Notes SL-029: A pinned context shown over the current context: one composed display plan, drawn through floats only

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Research, durable excerpt

`research/` is gitignored in place, so the load-bearing findings live here. The
full artefact (threads, legend, raw greps) is `research/research.md`; everything
below was verified against `src/` on 2026-12-11.

**The nine presented-cell reads.** `PRESENTED-CELL` is read outside its own
definition at `wm.lisp:504`, `:560`, `:573`, `:653`, `:675`; `seat.lisp:152`,
`:249`; `drag.lisp:20`, `:55`; `context.lisp:71`. All mean "the cell this pass
is for". This is the audit surface of the composition, and the design's choice
between "readers take the plan" and "`PRESENTED-CELL` becomes a stack" is
measured here.

**`PRESS-STRIP` is the observable case.** `seat.lisp:145` guards on
`(eq cell (STRIP-ACTIVATION-CELL activation))` against `(presented-cell wm)`,
and each chrome item carries the cell it was built from. So a press on the
pinned tier's strip is dropped unless the presented cell resolves to that tier:
per-item cell identity must survive composition.

**Chrome stacking is a global bucketing, not an order.**
`chrome.lisp:1016` raises all floating rings before all floating windows.
Pairing each float with its own rings and bars and sorting by (tier, then float
order) satisfies DEC-182 within a tier, DEC-242 on intersecting floats, and
ISS-032 at once — so ISS-032 rides along.

**Evaluation takes a cell, so a floats-only tier has no constructor.**
`EVALUATE-CELL` (`cell.lisp:246`) and `REPLAN` (`cell.lisp:271`) take a cell;
what they use is (tree, floating list, area, history, style, camera). Lean:
generalise the pair, keep `REPLAN`'s empty-plan-then-store discipline.

**`MOVE-TO-CONTEXT` already carries the layer.** `context.lisp:344`; the
detach-only branch is its third `cond` clause; `TOGGLE-FLOATING-IN-CONTEXT`
(`:286`) floats a named window in a named context lifting the box from that
context's rule plan. Together they are the whole of `pin`; no new primitive.

**Tidy is the destructive failure mode.** `TIDY-CONTEXTS`
(`context.lisp:179`) removes contexts from the list and their cells'
memberships go with them; `CONTEXT-BLANK-P` (`:41`) exempts named contexts, so
today a pad would survive by accident of naming (DEC-252).

**Line drift in RFC-003.** `CLICK-FOCUS` is `seat.lisp:117` (and already reads
`SHOWING-CELL`, so SL-025 landed); `SEND-FOCUS` `seat.lisp:239`;
`RAISE-OPERATIONS` `chrome.lisp:1016`; `SHOW-ZOOM` `plan.lisp:1186`;
`ADD-FLOATING` `cell.lisp:202`. Design cites the code, not the RFC.

**`SHOW-ZOOM` hides every other entry for both zooms** (`plan.lisp:1186`), so a
maximised window hides the pinned tier after this slice. IMP-128's known
regression: state it in the design, do not fix it here.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-11 · scoping · none

### Produced

- DEC-252 (storage), DEC-253 (focus), DEC-254 (float groups), DEC-255
  (detach-only) — the four rulings this slice implements.
- `research/research.md` — the pre-design round (gitignored; excerpt above).
- SL-030 scoped as the child slice; ISS-032 identified as a passenger.

### Learned

- Nothing yet; scoped, not designed.

### Open

- Which readers take the composed plan rather than a cell (research finding 1).
- Whether `EVALUATE-CELL` generalises to the (tree, floats) pair or gains a
  sibling (research finding 3).
