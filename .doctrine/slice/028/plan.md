# Plan — selection mode: a span of siblings groups into a container

**Abbreviated, informal.** Prototype-run plan: ordered steps, a verification
each, no phase sheets, no criteria ids. Design is `design.md`; scope is
`slice-028.md`.

Two witnesses run through the whole run. The accordion one:
`(accordion () a (tabbed () b c) d)`, focus `a`, at `history (a)` — a leaf with a
`:strip` bar above a folded tab group. The tab one, which `arrived-selection` gets
wrong: `(share-h () (tabbed () a b) d)`, span the two tabs, commit `share-v`.
Command witnesses live in `t/commands.lisp` beside the group tests; rect witnesses
in `t/chrome.lisp`, which builds a barred plan (`barred-plan`,
`t/fixtures/plans.lisp:39`) — a style with `:bar-height 0` folds nothing, so
nothing about a strip can be asserted without one.

## 1. Red: a span commits to a container

*Done:* `a-span-commits-the-folded-tab-group-with-both-tabs-intact`,
`a-span-commits-the-tab-group-where-arrived-selection-would-not`,
`a-span-over-two-containers-groups-them`.

    extend down once from a          -> items (a {tabbed b c})
    commit share-v                   -> (accordion () ((share-v () a (tabbed () b c)) 2) d)
    focus                            -> still a
    selection                        -> stands for the new group, level 1

And the whole-parent case, whose expected selection is the **new group**, not the
tab wrapper it sits inside:

    (share-h () (tabbed () a b) d), span (a b), commit share-v
      tree      -> (share-h () (tabbed () ((share-v () a b) 2)) d)
      selection -> the share-v, level 1 — not the tabbed at level 2

And the raised anchor: with the selection raised to a container, the span covers
that container's siblings, not the focused window's.

*Green when:* every witness fails for want of the command, not for want of a
fixture, and the expected tree is the literal the model prints.

## 2. Red: extend, narrow, stop, clear, cancel

*Done:* `a-span-extends-and-narrows-without-wrapping`, the mode, clearance and
click tests in `t/commands.lisp`, `t/mode.lisp` and `t/seat.lisp`.

- **Extend both ways** from the middle of a three-child container; items stay
  contiguous, in sibling order, and the anchor stays inside the run.
- **Narrow toward the anchor**: after growing down, the next down step pops the
  end that is not the anchor; a span at one member extends rather than popping.
- **No wrap**: previous from the first child does nothing; next from the last does
  nothing. The commit's `< 2` does nothing either, silently, leaving the tree and
  the focus alone.
- **Stale dies at read**: after an edit, after a focus change, and after a
  history change, the seat's span reads nil and the outline is the selection's
  again. Pinned as three separate cases, since `selection-level` answers 0 for all
  of them (design § 2).
- **A click ends the gesture**: the seat's keymap is `*root-keymap*` afterwards,
  the span is gone, the outline is gone, and the next arrow acts as a root key —
  the keymap and the effect, not just the outline.
- **A mode swap cannot strand a span**: entering another mode from selection mode
  leaves nothing behind.
- **Leaving ends it**: `Escape`, `space` and `Ctrl+g` each clear the span through
  `leave-mode` and nowhere else.

*Green when:* each fails today, and no existing test needed editing to suit them.

## 3. Red: the preview's boxes

*Done:* four tests in `t/span-chrome.lisp`, the span's chrome apart from the
selection's.

- `selection-outline` over the barred accordion witness: one box per member —
  `a`'s frame and the tab group's strip box — keyed `(:selection i edge)` so both
  survive.
- A container member that is *visible* resolves to its entry rect; a window
  member to its item frame; a container hidden inside a folded or in-tab parent
  resolves to nothing rather than to a lie.
- The master-stack case: a span over `a` and `b` in `(master-stack () a b c)`
  draws their two boxes, not a box that swallows `c`.
- `selection-outline` still draws the same four strips for an outlined container
  after it starts taking a list of items (`visible-container-rect` holds the
  entry step, `shown-item-rect` the rest) — the existing selection tests are the
  guard on the refactor.
- `wm-desired-chrome` with a live span: the span's items, and no selection
  outline.

*Green when:* the boxes match the members, and the existing outline tests are
untouched.

## 4. Green: one value, one predicate, one seam

*Done:* `src/model/span.lisp`, `selection-applies-p`, `tree-sibling`'s `:wrap`,
the chrome outline and the mode. Where the code names differ from the design, and
why, is `notes.md` § Implementation.

Per `design.md` § 2-§ 6: `selection-applies-p` extracted and `selection-level`
reading through it, both private to the model; the seat's `gesture` slot with
`seat-span` reading a span out of it; `span-of` and the cursor's run;
`tree-sibling`'s `:wrap`; the extend-and-narrow step; one exported `group-span`
with six lambdas in the mode's keymap; `selection-mode`'s keymap and its entry
command `start-span`; one selection outline over a list of items in `chrome.lisp`;
`end-gesture` and `enter-mode`'s exit-first; `tree-group`'s docstring.

*Green when:* steps 1-3 pass, the compile has zero warnings (POL-001), and the
new code reads as vocabulary the rest of the model already uses — no second
identity check, no second outline kind, no second exit path.

## 5. Gate: suite, lint, perturbation

*Done:* `just gate` green, `lint: 0 warnings`; `just perturb` green with
`selection-mode` among the emptied keymaps.

`just gate` (unit suite, zero warnings), then `just perturb` (POL-002). The
perturbation matters here: a new mode, keymap and root binding are exactly the
kind of shipped default it perturbs.

*Green when:* both green.

## 6. Human probe (VH)

*Status:* awaiting the user's live session — the only step that cannot be done
from here.

Hot-load into the running session and use the user's own layout: `Super+slash`
from `a`, extend onto the folded tab group, watch the boxes, narrow back, commit
`v`, then look at where the focus and the outline sit. Then the awkward ones: a
span inside a tab, a span inside a monocle, a partial same-rule span, a one-item
commit, `Super+i` first and a span at the raised level, and a click mid-span.

*Recorded as:* the answers in `notes.md` and on IDE-007; the design corrected in
place where the look contradicts it, with the reason and the cost.

## 7. Harvest

*Status:* next, after the probe.

`/harvest`: notes; a DEC for "a span is two items and a guard, not a stored run"
and for "the preview is per-member boxes, not a bounding box"; a DEC for "a mode
carries one gesture, and one `end-gesture` ends it" (it supersedes the
payload-slot enumeration DEC-058's exits each wrote out, and rules that a context
switch leaves the mode); a card for the tab-bar highlight a span deserves; a card
for the tab-entry
rect a span cannot see; memories for the traps (`tree-group` takes containers;
`arrived-selection` is not the group when the group sits inside a same-window
container; `selection-level` is not a liveness test; `tree-windows` signals on a
leaf; a bar-less style folds nothing; `"Super+/"` does not parse); the outcome on
IDE-007.

*Green when:* code and `.doctrine` are separate commits, each saying what changed
and why, and IDE-007 and IMP-138 are left better off than found.
