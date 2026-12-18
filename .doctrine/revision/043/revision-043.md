# REV REV-043 — reconcile SL-036

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-036 lets a window or a container be minimised: a float is shaded, a tile is folded or
shelved, and the child keeps its place as a bar. The code is as the design and the user's
audit rulings say (RV-246). The specs that cover the tree, the plan, focus, input and the
facade said nothing about it, and PRD-002 lacked the words. This revision brings the text
up to the code at `0aae1212`. It changes no rule about how orrery is built, and no
requirement's status.

Not here, as direct edits: SL-036's design document and its selectors, the notes on DEC-034,
DEC-154, DEC-156, DEC-193, DEC-194, DEC-250, DEC-326 and DEC-344, and RSK-012.

## Reconcile narrative

- SPEC-002, from RV-246 F-1: the `:minimised` mark and what edits do to it;
  `suppressed-windows` and `open-windows`; the shared split and `bar-extent` (DEC-316); the
  `:collapses` trait and the evaluator's bar for a rule without it; each rule's minimised
  child; master-stack's dealt and laid-out columns (DEC-343); strip orientation (DEC-324);
  shaded floats; the stacking order; `bar-caption-window` (DEC-331); `:bar-minimised`
  (DEC-346); no size for a suppressed window, and 0 x 0 once for one never sent a size
  (DEC-326).
- SPEC-003, from F-1 and F-9: minimising changes no membership; suppression and the readers
  that skip suppressed windows (DEC-328); explicit focus restores through `restore-item`;
  container activation (DEC-331); arrivals land open, and a move into a context that holds
  the window minimised opens it there (ISS-054); the three commands; a client's request
  (DEC-336).
- SPEC-005, from F-1: `rule-traits-with` (IMP-181), `*double-click-interval*` and
  `style-bar-minimised` in the export table; the `:collapses` trait for a user's rule; the
  three commands; `:bar-minimised`; the interval among the tunables.
- SPEC-006, from F-1 and F-6: a new subsection, Presses on bars: what each gesture does,
  recognition as a pure value, the interval as a variable of 300 ms by default (DEC-344),
  the ignore interval after a restore, the drag threshold, lost holds, no resize on a
  shaded bar; the touch case of RSK-012 as a concern; `take-focus` refuses a suppressed
  window.
- PRD-002, from F-2: minimised, open, suppressed, shade, fold, shelve.

The edits are in the files themselves; `jj diff` on this revision's commit shows each one.
