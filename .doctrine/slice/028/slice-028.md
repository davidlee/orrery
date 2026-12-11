# Selection mode extends a span of siblings and groups them into a container

## Path

A **prototype run** (`PROTOTYPE.md`), in service of IDE-007. No managed design
run, no plan phases, no criteria ids: this folder holds `design.md`, `plan.md`
and `notes.md` written by hand. The change reaches `src/model` and
`src/commands`, so the config rung does not apply — it is a real change, made
light. `doctrine slice status` is moved by hand; the ending — keep in place or
re-slice — is the user's decision, taken against the live look and review.

## User Impact

Sibling windows can be chosen as a group in one gesture and made a container in
one keystroke, where today it takes a pair of throwaway groups around the
neighbours (IDE-007's `create-h` example). `Super+slash`, arrows to widen or
narrow the span, `m h v o t a` to commit it to a rule, `space`/`Escape`/`Ctrl+g`
to walk away.

## Context

IDE-007 carries the shape and the planning handoff. The code it rests on was
probed on 2026-12-11:

- **`tree-group` already takes a container member** (`tree.lisp:558`): `a` plus
  the folded `(tabbed () b c)` gives
  `(accordion () ((share-v () a (tabbed () b c)) 2) d)`. The group takes the
  summed weight (2), members keep 1, the subtree keeps its rule and params,
  `d` stays outside. Only the docstring says "windows".
- **`arrived-selection`** (`selection.lisp:196`) is exactly "the outermost
  container below the root whose windows are all among the members" — level 1,
  `outlined-container` **eq** the new group. No new selection code.
- **`selection-outline`** (`chrome.lisp:854`) is a rect under `selection-key`,
  and `chrome-operations` diffs by key — so the span's outline can *be* the
  selection outline, drawn round a different rect. No new chrome kind.
- **The rects exist**: `plan-item-rects` (`chrome.lisp:401`) for a window,
  `folded-container-rects` (`chrome.lisp:410`) for a strip. On the witness under
  a barred style the union of `{a, tabbed}` is `(0 0 1000 580)`, contiguous.
  A style with no bar height folds nothing at all.
- **No non-wrapping sibling step**: `tree-sibling` (`tree.lisp:697`) hardcodes
  `:wrap t`; `neighbour` already takes `:wrap` (`lists.lisp:7`).
- **Same-rule wrapping nests** rather than preserving geometry: a partial span
  under the parent's own rule gets the doubled gap, which is what the gesture
  asked for, not a bug.

The user's rulings of 2026-12-11, which `design.md` takes as settled: the
preview is the selection outline and the selection is shown while spanning; the
mode is on `Super+/`; a span inside a tab is allowed and inside `overlay` is
refused; the `< 2 members` gate is on the action, not the selection; leaving is
`leave-mode`, a click cancels by way of the same guard; climbing is
`Super+i`'s job before entering, not the mode's.

## Scope & Objectives

A transient span on the seat, grown and narrowed by arrow keys at the selection's
level, drawn as one outline box per member, and committed to a container by a rule
key through `tree-group`, with the selection landing on the group. One identity
guard (`selection-applies-p`), one exit (`leave-mode`). See `design.md`.

## Non-Goals

- **Climbing inside the mode**, marks, non-contiguous sets, click-to-select
  (IDE-001, IDE-002), swap/move/rotate while spanning.
- **Tab-entry span rects, and a bar highlight for spanned tabs**: a span inside a
  `tabbed` parent is allowed but its preview shows only the active pane, because
  tab entry rects are not published inventory (IMP-067, IDE-001). Highlighting the
  spanned tabs is a follow-up card.
- **A monocle refusal**: spans inside `overlay` are allowed; the boxes coincide
  and claim nothing false.
- **The `group-*` command family** (IMP-138): untouched; the span's commit is its
  own door, and promotion of either is a later decision.
- **Param entry, presets, or a rule chooser**: the six rules by letter, and
  nothing else.

## Summary

<!--// filled at reconcile //-->

## Follow-Ups

<!--// filled at reconcile //-->
