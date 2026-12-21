# ISS-060: Accordion move onto a container slot: shipped as slot-taking though ISS-036 records it reverted and unruled

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-21 in the SL-044 design review (RV-268 F-2), at the user's
request: "idk if accordion's behaviour there is actually intentional".

## The behaviour in question

A directional **move** (Super+Shift+arrow, `tree-move`) of a window inside an
`accordion`, along its axis (up/down), towards a neighbouring child that is a
**container** (a tab group, a column).

Two possible answers:

```
(accordion () a (tabbed () b c) d)      move a :bottom

  slot   (accordion () (tabbed () b c) a d)   a and the tab group change places
  enter  (accordion () (tabbed () b a c) d)   a joins the tab group as a tab

(accordion () (share-v () a b) c)       move c :top

  slot   (accordion () c (share-v () a b))    c and the column change places
  enter  (accordion () (share-v () a b c))    c joins the column
```

**What `main` does now: slot.** `accordion-step`
(`src/model/direction.lisp`, traits `:step 'accordion-step` in
`src/model/builtin-rules.lisp`) answers `(:replace CHILDREN ENTRY)`, swapping
the two children, whether the neighbour holds a window or a container. Four
rows in `*worked-moves*` (`t/direction.lisp`, "accordion: …") pin it.

**What every other rule does: enter.** `take-step` enters any non-minimised
container a step names (DEC-024: "It names a sibling that is a container: W
leaves P and enters it"). For example `(share-v () a (tabbed () b c) d)`, move
`a :bottom` gives `(share-v () (tabbed () b a c) d)`. SL-044 keeps this for a
step along a tab bar onto a container tab (RV-268 F-2, user option A).

Leaving is the same either way: a window inside a column at its end climbs out
beside the column (`(accordion () (share-v () a b) c)`, move `b :bottom` gives
`(accordion () a b c)`).

## The mismatch

ISS-036 (triaged) proposed slot-taking and records a user decision for it
("An accordion's children are its slots, and taking a slot is a swap"). Its
later sections say the change was then **reverted** on the user's instruction
(2026-12-11): "Do not re-land it without an approved sketch, and not before the
user's ruling on whether move-through-a-concertina should behave this way at
all." They also record that the press the user had meant was focus
(`Super+Down`), not move.

The code is on `main` anyway. The revert moved the `main` and `stable`
bookmarks back, but the following commits were made on top of the change:
`npvovvppntuw` (accordion: a step along the axis takes the neighbour's slot) →
`unntqysykuwk` → `uqqtwqruqnwz` ("ISS-036 back to triaged; change reverted
from main and stable") → `urooswwuyomm` → `zsmmrpxzykwx` (focus: reach a
folded container…), which is in `main`'s ancestry (checked with `jj log`,
2026-12-21). So the "reverted" change came back in with its descendants.
(Inference from the history: nobody re-landed it on purpose.)

`accordion-step`'s docstring cites "SPEC-002 § Directional movement; ISS-036",
but SPEC-002 has no accordion exception: it says only "A step to a container
enters it".

## To decide

1. Should a move along an accordion's axis onto a container child take its
   slot, or enter it like every other rule?
2. Then make the records and code agree: keep `accordion-step` and give it a
   DEC and a SPEC-002 exception, or remove it and its four test rows.
   Either way, update ISS-036.

## Resolved (2026-12-22, SL-046 reconcile, REV-051)

Answer to question 1: it takes the slot, and so does a move in every other rule
(DEC-400). Question 2: `accordion-step` is gone, as the accordion is no longer an
exception. SPEC-002 § Directional movement says so.
