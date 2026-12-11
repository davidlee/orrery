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
regression: state it in the design, do not fix it here. **Superseded:** DEC-259
resolves zoom inside a tier, so the pin stays above a maximised base window.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-12 · design reviewing, run revision 63

### Produced

- DEC-252 to DEC-268, less DEC-254 (SL-030's). DEC-267 amends DEC-256; DEC-265
  narrows DEC-252.
- `design.md`: seven sections, all unreviewed by the user. Codex reviewed all
  seven at `3531c8b0`; its findings are integrated in the text.
- `research/research.md` (gitignored; excerpt above). Predates the design.

### Learned

- The user's `~/.config/orrery/commands.lisp` wraps `plan-inputs`. User,
  2026-12-12: that file is mutable as part of this slice and must not compromise
  the internals. So `plan-inputs` gains the tree as its first value; Codex's
  suggestion to keep its shape for the wrapper's sake was declined.
- River renders between any two manage sequences (`WindowManager.zig`,
  `manageFinish` to `renderStart`), so nothing can change between a manage and
  its render. Codex withdrew its concern.
- ISS-032 was already fixed before this slice.

### Declined from the Codex review

- Limiting the switcher to windows actually visible. Super+Tab reaches windows
  behind a tab or a zoom today, and choosing one reveals it.

### Open

- Design review: seven sections await the user.
- IMP-122 is in progress elsewhere, and its landing is an entry criterion. It now
  delivers only the result of `move-to-context`: `:moved`, `:detached` or
  `:unchanged`, and nil when refused.
  User, 2026-12-12: SL-029 takes the refusal of a tile bound for a floats-only
  context. The design and scope say so as of run revision 57.
- RV-122: ten findings, four verified and six answered; the raiser has yet to
  verify those six. IMP-144 holds
  the second-seat remainder.
- Scope still to reconcile with the design at `review.scope`: it names `init.lisp`
  for `pin` and `unpin` where the design says `commands.lisp`, and describes the
  joined plan DEC-267 replaced.
