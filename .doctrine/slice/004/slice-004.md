# Nested containers: tree edits, collapse, insertion hint and directional move

## Context

SL-003 (IMP-007) built ADR-004's pipeline for one cell (CPT-001) whose
layout tree (CPT-002) has a flat root: tree value, pure edits, rules
(CPT-003), evaluator, plan (CPT-004) and the L2 applier. The tree type,
the evaluator and `normalise` are already recursive. `normalise` already
has ADR-004 §4's full form (prune empty containers; collapse a one-child
container whose rule is transparent) and is tested on nested trees. But
no edit creates or crosses a container, so the WM only ever holds a flat
root.

This slice delivers IMP-009: the second cut of ADR-004. It adds the edits
that build and cross containers, the cell's pending insertion hint, and
the directional operations of DEC-018 (accepted decision: directional
focus reads the plan; directional move follows the rule's axis).

```
before (SL-003)            after (this slice)
root: share-h              root: share-h
 ├─ a                       ├─ a
 ├─ b                       ├─ (overlay)          ← a container the user made
 └─ c                       │   ├─ b
                            │   └─ c
                            └─ d                  ← placed by an insertion hint
```

Constraints: ADR-002 (the WM thread owns state; edits arrive through the
mailbox), ADR-003 (decisions are pure L1 functions; L2 stays thin),
ADR-004 (tree, rule metadata, canonical form, hint), ADR-005 (one tree per
cell), POL-001 (zero warnings), REQ-024 (layouts unit-tested without a
compositor).

## Scope & Objectives

- **Edits that create and cross containers** (REQ-025), each tree → tree,
  ending in `normalise`:
  - *split*: set a pending insertion hint on a window (target and side).
    The next insert uses it only if the target is then focused: the new
    window goes beside the target, in a new container when the target's
    container does not already run that way (ADR-004 §4, DEC-025). No
    structure exists until then.
  - *move into* and *move out* are directional move (below), not edits of
    their own (agreed 2026-12-04; research finding 1, i3 / sway
    behaviour).
  - *group* (replaces the earlier *wrap*; DEC-026): `tree-group` puts a
    window and other windows already in the tree into a new container of
    a given rule. Commands `group-<direction>` group the focused window
    with its neighbour in that direction. With no other window it is the
    one-member case, which persists only under a non-transparent rule
    (REQ-025 criterion 3); it has no command of its own.
- **The pending insertion hint** as cell state (ADR-004 §4): set by
  *split*, consumed by the next insert, cleared when its target window
  leaves the cell.
- **Directional move** (DEC-018, REQ-014 criterion 3, REQ-025 criterion
  2; DEC-024): a step within the parent as its rule's direction handler
  answers (DEC-022); a sibling container in that direction is entered,
  one level; with no step, out to the nearest ancestor that has a place
  beside the subtree it left; a rule with neither axis nor handler
  answers next/previous in order. `master-stack` gains a direction
  handler and loses its axis declaration.
- **The lineage** (DEC-023): a window's chain of ancestors, with one
  rebuild function; the shared L1 primitive for directional move, group,
  the hint and edge resize's ancestor climb. The climb is in scope
  (DEC-028): an edge-move handler returns nil for "not my edge".
- **Directional focus** (DEC-018, REQ-014 criterion 2): a pure function
  `(plan, window, direction) → window` (gliver's algorithm,
  `docs/GLIVER-VS-ARGEN.md` §5.10), over visible entries, no wrap
  (DEC-027). Commands that read a plan evaluate one on demand (DEC-032).
- **IMP-021 first:** separate whole-tree edits from window-targeted edits;
  no implicit NIL-means-root.
- **Axis single-sourced** for `share-h` / `share-v` (the minimal part of
  IMP-026; the rest of IMP-026 stays in the backlog).
- **Commands and default bindings** for the above, through SL-002's
  keymaps (DEC-030), and `cycle-root-rule` for the root's rule (DEC-029).
- **Existing commands on nested trees.** Set-rule, cycle-rule, swap,
  promote and edge resize act on the focused window's container; check
  each behaves sensibly when that container is not the root, and that
  `overlay`'s derived active child (ADR-004 §5) works at any depth.
- **Property tests over random edit sequences:** the tree stays in
  canonical form (`normalise` is a fixed point); every window appears
  exactly once in the tree and in the plan; an edit never loses or
  duplicates a window.

Delivers REQ-025; the directional parts of REQ-014.

## Non-Goals

- `run` and camera (REQ-013), `grid` (REQ-012), centred master.
- The floating layer (REQ-016), fullscreen (REQ-015).
- Contexts and the cell matrix (IMP-003), multiple outputs (IMP-004).
- Pointer-driven moves and drag-to-split.
- Gaps, borders, title bars or tab bars. A visible one-tab `overlay` is
  structurally present but nothing draws its tab yet.
- Persisting trees across restarts.
- Min-size-aware `share` (IMP-010); rule-param scoping (IMP-023).

## Affected surface

- `src/model/tree.lisp` — new edits; possibly a path/zipper helper for
  edits that touch two containers.
- `src/model/rule.lisp`, `src/model/builtin-rules.lisp` — axis metadata
  read by directional move (IMP-026 touches the same traits).
- `src/model/plan.lisp` or a new L1 file — directional focus over the plan.
- `src/wm/cell.lisp` — the insertion hint; clearing it on removal.
- `src/wm/wm.lisp`, `src/wm/seat.lisp` — adopt consumes the hint.
- `src/commands/commands.lisp`, `src/session/keymaps.lisp` — commands and
  default bindings.
- `src/packages.lisp` — exports.
- `t/` — unit and property tests; thin headless integration.

## Risks, assumptions and open questions

- **Assumes SL-003 closes first.** It is in reconcile (REV-001 approved;
  close pending). This slice builds on its tree and edit API; design
  should read the code as it lands.
- **OQ-1 — directional focus here?** Answered 2026-12-04 (user): in
  scope.
- **OQ-2 — fold IMP-021?** Answered 2026-12-04 (user): in scope, first
  phase.
- **OQ-3 — IMP-026?** Answered 2026-12-04 (user): only single-sourcing
  `share-h` / `share-v` axis; the rest stays in the backlog.
- **Insertion-hint semantics.** What rule the new container gets (by side:
  right/left → `share-h`, below/above → `share-v`?); whether the hint
  survives a focus change; what happens when the target's container
  already has the hinted axis (insert beside, no new container — i3
  behaviour). Research to compare i3 and sway.
- **Entering a container** by directional move: where the window lands
  in a parallel container (first or last by direction, i3) and what
  happens in a perpendicular one (i3 descends into its focused child).
  Design decides; research.md Thread 3.
- **Edge resize across levels.** SL-003's edge move edits sibling weights
  in one container. In a nested tree, the edge the user names may belong
  to an ancestor (i3 walks up to the first ancestor with that axis).
  Possibly in scope as part of "existing commands on nested trees"; design
  decides.
- **Focus after a move.** The moved window keeps focus; `overlay`'s active
  child follows from the focus history. Confirm no edit leaves focus on a
  window absent from the plan.
- **Property-test generators** must produce valid nested trees and edit
  sequences; SL-003's property tests are the precedent.

## Verification intent

- L1 unit tests for each new edit, the hint's lifecycle, directional move
  under each rule kind (axis matches, ancestor match, no axis), and
  directional focus (strict pass, diagonal fallback, offscreen excluded).
- Property tests over random edit sequences: canonical form holds; every
  window appears exactly once in tree and plan.
- Headless integration, kept thin: split then open a window, and the new
  window reports the expected size; move out of a container restores the
  flat arrangement.
- `just` test and lint gates green with zero warnings (POL-001).

## Summary

## Follow-Ups
