# CHR-032: Re-audit SL-025's site classification once a second context is shown

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From SL-025's design (DEC-247). With one context presented, `showing-cell` and
`presented-cell` answer the same cell, so a misclassified site passes every
test. Two-cell behaviour tests catch the window-taking sites; the census keeps
the table complete. What nothing catches is the sites acting on the focused
window, whose subject comes from the presented cell's focus history — under
either name they answer the same cell today, and they diverge only once a
second context is shown.

When IMP-114 shows a second context (a pinned layer or a pad), read SL-025's
classification table against the running system and correct what is wrong. The
user's expectation, 2026-12-10: the errors show up quickly then, and finding
nearly all of them is cheap.

## What SL-025's audit added (RV-118 F-10)

Beyond the classification, this item carries four things the slice could not
close while one context is shown:

- **Two refusal branches become reachable.** `edit-float-box`
  (`src/commands/commands.lisp`) now writes nothing when no presented cell holds
  the window, and `click-focus` (`src/wm/seat.lisp`) guards its own membership
  test before the resolver. Both are unreachable today because every caller
  hangs off a `float-focused-p`/focus read that just resolved the same cell;
  under a pad or a pinned layer they are the paths a shown window travels.
- **Re-read the neutrality claim, do not recount it.** `notes.md` (PHASE-03's
  section) argues from every writer of a focus occurrence — `take-focus`,
  `remember-window`, `replace-stored-history`, `forget-occurrences`,
  `commit-switch` — that none leaves an occurrence in a cell that stopped
  holding its window. The argument is what to test, not the check counts.
- **The positive path of `edit-float-box` has no test.** With one context shown,
  the only reachable branch is the refusal: no test would fail if a write still
  used the *presented* cell's area and style, because every fixture has showing
  == presented. A second shown cell makes the positive case writable; write it
  then.
- **The float half of the invariant has no property coverage.**
  `history-defect` (`t/properties.lisp`) reads `observation-leaves`, which is
  `tree-windows` only, and the context world has no float step — so a floating
  window's occurrence is unexamined by any generator. Either teach the world a
  float step or record the gap where the invariant is stated.

## Resolved by SL-029 (2026-12-14, RV-147 reconcile)

SL-029 design.md § Commands does the classification audit against two shown
cells; notes.md § "Classification (CHR-032)" records it as landed. The positive
path of `edit-float-box` is tested (a pinned window resized by key writes its
box), and the property world gains float, pin and unpin steps, so a floating
occurrence is now generated.
