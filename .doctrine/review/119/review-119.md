# Review RV-119 — code-review of SL-028

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Two independent passes by the same reviewing model, at two different biases, over
the whole SL-028 delta (`jj diff --from f40866f8 --to 0af3ad19`): the model
(`span.lisp`, `selection.lisp`, `chrome.lisp`, `tree.lisp` docstrings), the WM
(`mode.lisp`, `seat.lisp`, `wm.lisp`), the commands and their keymap, and the
tests.

- **Pass 1 — idiom and taste.** Is this the smallest expression the problem
  admits? Does `rect-outlines`/`rect-selection-outline`/`span-outline` share one
  seam or three near-copies? Does the span struct earn its slots, and is the
  state compartmentalised or smeared across the readers? Are the macro-minted
  `span-*` commands data-shaped or code-shaped? Does each definition sit in the
  file whose concept it is?
- **Pass 2 — correctness and edges.** Does the validity guard hold at every
  boundary (stale tree, stale history, a level-0 focus, a raised selection)? Can
  a span survive a mode replacement or an error mid-command and leave
  `selection-mode` sticky? Do the run's two ends behave as designed when an arrow
  points at the anchor, and can narrowing empty the run? Does the commit pick the
  group it created and not its parent (`selection-of` on the actual new group)?
  Do the boxes behave at `inner-gap 0`, on a member whose rect cannot hold the
  stroke, on a folded container, and under the raise pass?

Invariants the subject is held to: a span wraps a selection and is guarded by
`selection-applies-p` (never a second copy of level/tree/history); the span
wears the selection's chrome (width, colour, raise priority) because it *is* the
selection being made; `leave-mode` is the one clearer; `tree-group` is the commit
and needs no change; the model stays pure and below, the appliers above
(ADR-003/ADR-004), all state on the WM thread (ADR-002).

The bodies are likely buried in: the run-narrowing arithmetic in `span.lisp`, the
`span` slot's lifetime in `seat.lisp`/`wm.lisp`, the interaction of the span with
`desired-chrome`'s ordering and `raise-operations`, and the tests' willingness to
pin behaviour rather than shape (STD-002).

## Synthesis

Eight findings, none blocking; every one dispositioned `fix-now` bar the major,
which was a record defect (`design-wrong`) and is fixed in the record. The round
landed in one pass:

- **The model boundary** (F-4): `SPAN-OF` in `orrery.model` replaced the five reads
  and the re-test that `START-SELECTION` was assembled from, keeping the fallback to
  the focus when the seat's selection is stale; the span's constructor and its
  `selection` reader are private again.
- **The outline seam** (F-5): one style-aware single-rect renderer,
  `STYLED-RECT-OUTLINE`, with the span owning its own index — `RECT-OUTLINES` and
  `RECT-SELECTION-OUTLINE` went, and the two entry points left are the selection's
  and the span's.
- **Shape and naming** (F-6, F-7, F-8): `DEFINE-SPAN-COMMANDS` takes plain rule
  names and interns in `ORRERY.COMMANDS` explicitly (the rule symbols are
  `ORRERY.MODEL`'s, so deriving the package would have defined the commands
  nowhere the keymap looks); `t/chrome.lisp` has one key helper and one span plan
  builder instead of two of each; `CHROME-KEY-KIND`'s enumeration names every kind
  in use and `DESIRED-CHROME`'s keyword is `:SPAN-ITEMS`.
- **The record** (F-2, F-1): design § 2/§ 3 rewritten to the landed cursor model —
  a `(selection cursor)` pair whose run is derived, one narrowing rule, no
  `item-windows` — and § 4 gained the root case with its measured cost (at a root
  ratio of 2/3 the redundant inner group narrowed the master from 651 to 484 px).
  `plan.md` and `notes.md` followed.
- **The tests** (F-3, F-2): the raised one-item fixture now raises from `b`, where a
  span actually stands, and asserts the mode and the run before committing; a
  backwards-grown run's narrowing step is pinned; three `SPAN-OF` tests cover the
  stand.

Two claims changed under execution. F-1 reproduced as raised. F-3's stated cost was
wrong: deleting the commit's `(or kept selection)` fallback fails two other tests,
so the fallback was covered — what was vacuous was one assertion. The narrower
mutation (`kept` alone) now fails exactly the fixed test, and the old `a` fixture
passes under it, which is the finding and the fix reproduced.

Three dispositions were amended after the user's adjudication: root nesting stays
and is documented rather than no-opped; the one-item fixture raises from `b`; the
model factory is `span-of` with the test helper renamed. The raiser's verification
above is the orchestrating agent's, each claim re-run here before acceptance.
