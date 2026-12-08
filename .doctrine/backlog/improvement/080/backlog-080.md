# IMP-080: master-stack master position and entry

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in the navigation survey (2026-12-06). REQ-009 (`in-progress`) says:

1. "Master position can be left, right, or centre; centre splits the remaining
   width between two stacks."
3. "Whether a new window becomes the master is configurable."

Built today: `master-stack` places the first child on the *left* at `:ratio`
and ignores the master's own weight; `master-stack-entry` makes a newcomer the
master only when it travels `:right`. There is no right or centre position and
no switch for entry. So two of REQ-009's three criteria are unimplemented, not
merely unpolished.

Cheapest paths, in order of cost:

- **Right** — `mirror` (SL-014: reverse a container's child order) puts the
  first child on the right, but reverses the stack with it. A rule-level
  `:master-side` param is honest and small: one branch in `master-stack`, and
  `tree-set-param` already exists to set it (though no command exposes
  `set-param` — IMP-019).
- **Centre** — genuinely two stacks, so a new rule or a composed tree
  (IDE-003's "master layouts as composed trees" is the structural answer).
- **Entry** — `master-stack-entry` already receives `:entry-policy` through
  `&rest inputs`; exposing it as a param is a small change.

Not a navigation command, which is why it is not in SL-014; but it is the
layout surface those commands will be used against.

Related: REQ-009, IMP-023 (rule-owned params), IMP-026 (rule geometry
accessors), IMP-055 (declared params), IMP-051, IDE-003.

## Design sketch (2026-12-07, with the user)

Working model, built on below; not yet a design:

- One rule, `master-stack`, with one new param `:left-max` (k; named by the user, 2026-12-07): at most how many
  stack children sit in a column left of the master; the rest sit right.
  k = 0 is master-left, k = all is master-right, otherwise centred. A target,
  clamped; no per-child state, no repair. Survives `cycle-rule` because
  `tree-set-rule` keeps params (prerequisite: IMP-023, shared-key hazard).
- Uneven stacks are wanted (user), and must not reset after cycling layouts;
  excessive state fiddling is not wanted (user).
- The middle slot may hold a container, not necessarily an empty one (user).
  Already possible: a nil `:beside` answer groups the master in a new
  container. Pin with a test. No ADR-004 revision needed.
- Column geometry via `split-weighted` (absorbs IMP-026 F-21).
- Centred: `:ratio` is the master width; the two side columns split the rest
  equally.

Settled with the user:

- **Crossing columns (option C):** moving towards the master swaps with it, as
  today; explicit commands raise and lower k; and up at the top / down at the
  bottom of a stack column hops the window to the same end of the other
  column (a ring around the master), k ± 1. The step handler then answers
  with a rebuilt container — an extension of DEC-024's handler vocabulary, to
  be recorded as a new decision.
- **A hop never empties a column (option A):** at a column's last window the
  end climbs as today. Rationale (user): emptying is not undone by reversing
  the move, and the k commands give that outcome when wanted. So directional
  moves never change the number of columns; side layouts behave as now.

- **Small stack (option a):** the right column fills first. Left column gets
  min(k, n − 1) for an integer k (n = stack children), so with one stack
  window the master stays left; `:left-max :all` gives n (master-right).
  Rejected: plain min(k, n) (master flips sides as the second stack window
  comes and goes); a gap beside a centred master.

- **Lone master:** fills the area, as today. A centred lone window on an
  ultrawide is the scrolling layout's job (REQ-013), not this rule's (user).
- **Entry into a centred container (option ii, user's pick for now):**
  arriving `:right`, the window enters the *top* of the left column, k
  unchanged; a full column overflows its bottom window to the top of the
  right column. In list terms this is a plain insert at stack index 0, so
  the entry handler still answers a position. Arriving `:left`: joins the
  right column. Rejected: growing k on entry (i); becoming master (iii).

- **Criterion 3 (option a, for now):** a new `*new-window-policy*` value,
  `:first-in-focused` — first in the container holding the focus, so master
  in a master-stack. One case in `policy-position`, rule-agnostic. Rejected
  for now: a per-container `:newcomer` param via a new rule trait — maybe
  later, driven by window/container rules, only on a felt need (user).
  Rejected: counting root-only `:first` as done.

- **k command (agent default, unopposed):** one `adjust-left-max` (±1),
  stepping from the *visible* left count, not the stored cap; reaching every
  stack window stores `:all`; floor 0. Reaches left, centred and right.
- **Mirror (option a):** a per-rule `:mirror` trait; default reverses
  children (DEC-161). master-stack's swaps the columns: master stays master,
  each column keeps its order, k becomes the old right count. Amends DEC-161
  for this rule (its note leaves master position to this item); record as a
  new decision. Rejected: mirror promoting the last stack window.

New decisions to record at design: step handlers may answer with a rebuilt
container (extends DEC-024's vocabulary); the `:mirror` trait (amends
DEC-161). Prerequisite: IMP-023 (rule params share keys across rule
switches). Slice-sized: rule, four handlers, entry, mirror trait, new-window
policy, command.

## Note (2026-12-08, SL-019 reconcile, REV-024; user reply "approved")

Done by SL-019: master left, centred or right by `:left-max` (criterion 1), and the `:first-in-focused` new-window policy (criterion 3). REQ-009 → active (REV-024).
