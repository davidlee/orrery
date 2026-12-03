# Arrangement core: flat layout tree, rules, evaluator and plan

## Context

orrery arranges windows with the spike's contract: a layout is a function
`(count area) → rects` over the WM's flat window list
(`src/model/layout.lisp`), and `arrange` in `src/wm/wm.lisp` writes each
rect onto its window and sends the size straight away.

ADR-004 replaces that. Layout state is a stored *layout tree* (CPT-002) of
nodes, each with a *rule* (CPT-003): a pure function that places the node's
children. One evaluator derives a *plan* (CPT-004), `window → (rect,
visibility)`, which is the only published geometry. ADR-005 places one tree
in each *cell* (CPT-001): one context on one output.

This slice delivers IMP-007: the first of two cuts of ADR-004. It builds the
whole pipeline for one cell whose tree has a flat root. IMP-009 adds nested
containers.

```
cell: tree (flat root: rule, params, weighted windows)
        │ evaluate (pure, L1)
        ▼
      plan ──► applier (L2) ──► river: propose size, position, show/hide
```

Constraints: ADR-002 (the WM thread owns state; edits arrive through the
mailbox and land in a manage sequence), ADR-003 (decisions are pure L1
functions; L2 appliers stay thin), POL-001 (zero warnings), REQ-024 (every
layout unit-tested without a compositor).

It follows SL-002 (key bindings), which reshapes `src/wm/` and adds the
per-seat focus history and the command and keymap mechanism this slice
uses.

## Scope & Objectives

- **Tree value.** An immutable, recursive layout tree in L1: a container
  has a rule, params and ordered children; each child is a container or a
  window and carries a weight. ("Container" is PRD-001's word; ADR-004
  says "node", which river also uses for its scene nodes.) Only a flat root is ever built here, but the type and
  the evaluator are recursive from the start.
- **Pure edits.** insert, remove, reorder (swap with neighbour, promote to
  first), set rule, set weight, set a rule param, move an edge. Each is
  tree → tree and ends in `normalise`, built in ADR-004 §4's full form
  (prune empty containers, collapse transparent single-child ones) and
  tested on nested trees, although the WM builds only flat roots here.
- **Rules.** `share` (horizontal and vertical), `master-stack` and
  `overlay`, each named by a symbol so a redefinition at the REPL takes
  effect on the next manage sequence (REQ-001). Each declares its metadata:
  axis, single-child transparency, optional edge-move handler.
- **Evaluator and plan.** One pure function from (tree, area, focus
  history) to the plan. A rule result that cannot be sent to river is an
  evaluation failure.
  Rounding happens once, here. `share` children exactly partition the
  parent.
- **Cell.** The WM holds one cell that owns the tree. Code is written
  against the cell, so ADR-005's matrix later changes how a cell is found,
  not how it is used.
- **Applier.** `arrange` and `render` read the plan: propose sizes, set
  positions, and hide or show windows by the plan's visibility (needed by
  `overlay`). The requests are computed as pure operation lists in L1;
  the L2 functions only send them. Windows no longer store their own rect as layout state.
- **Derived focus.** `overlay` shows the most recently focused child, read
  from the focus history; nodes store no focus pointer (ADR-004 §5).
- **Commands.** The actions that exercise the above, bindable through
  SL-002's keymaps: choose the root's rule, focus next and previous, swap
  with neighbour, promote to master, and resize by moving one named edge
  of the focused window (DEC-017: resize by key; CON-001).
- **Retire the spike contract.** `*layout*` and `(count area) → rects` go;
  `master-stack` becomes a rule.

Delivers REQ-009 (side master only), REQ-010, REQ-011, REQ-024 for these
rules, and part of REQ-008 and REQ-014.

## Non-Goals

- Nested containers, collapsing single-child containers, the pending
  insertion hint, directional move (IMP-009, REQ-025).
- Directional focus (DEC-018). It is a pure function of the plan and could
  follow soon, but it is not needed to replace the spike.
- The `run` rule and camera (scrolling, REQ-013); `grid` (REQ-012); centred
  master (rest of REQ-009).
- The floating layer (REQ-016), fullscreen (REQ-015), scratchpads.
- Contexts and the cell matrix (IMP-003), multiple outputs (IMP-004),
  reserved space (REQ-019).
- Gaps, borders and title bars. The evaluator is the one place they will be
  applied, but nothing draws them yet.
- Pointer resize of tiled windows (DEC-017).
- Reading the plan from other threads without the mailbox. ADR-004 notes it
  as possible; ADR-002 still governs.

## Affected surface

- `src/model/` — new tree, rule, evaluator and plan files; `layout.lisp`
  replaced; `geometry.lisp` extended.
- `src/wm/` — the cell; `arrange`, `render`, adopt and reap rewritten as
  plan appliers and tree edits.
- `src/commands/` (from SL-002) — the new commands and default bindings.
- `src/packages.lisp`, `orrery.asd`.
- `t/` — unit and property tests for L1; headless integration tests.

## Risks, assumptions and open questions

- **Assumes SL-002 has landed.** The focus history, per-seat focus and the
  command mechanism come from it. Designing before it lands risks
  designing against code that moves.
- **QUE-005 (client-refused sizes).** Today `window-width` and
  `window-height` record what the client took. Answered 2026-12-03: the
  plan holds cells only; `render` aligns a mismatched window in its cell
  (centred if smaller, top-left if larger). Min-size-aware `share` is
  deferred (IMP-010). Design adopts this.
- **Hide and show.** `overlay` needs river's requests for hiding a window.
  Research must confirm the request names, and that they are legal in a
  manage sequence.
- **Rule signature.** ADR-004 fixes its shape, not its Lisp form: what a
  rule receives for each child (weight only, or the child), and how
  visibility is returned. Design decides.
- **Property testing.** No property-test library is in use yet
  (`t/generator.lisp` tests the protocol generator; it is not a
  precedent). Design chooses a library or FiveAM's own `for-all`.
- **Live redefinition.** EVD-001 showed a redefined layout re-lays out
  windows. The new rule lookup must keep that property; it needs a test.

## Verification intent

- L1 unit tests for each rule and each edit, with no compositor.
- Property tests: `normalise` is idempotent; every window appears exactly
  once in the tree and in the plan; `share` children exactly partition the
  parent; an edit never loses or duplicates a window.
- Unit tests on the pure operation lists for positions, alignment,
  visibility and stacking: river reports sizes only, so no integration
  test can observe them.
- Headless integration (foot clients), kept thin: windows report the
  plan's sizes; switching the root to `overlay` and back restores the
  arrangement; a rule redefined from the test thread changes the
  arrangement; a close in a manage sequence that then fails leaves no
  plan naming the closed window.
- A human check that `overlay` shows one window and hides the rest: river
  does not report visibility.
- `just` test and lint gates green with zero warnings (POL-001).

## Summary

## Follow-Ups

- IMP-009: nested containers.
- Directional focus over the plan (DEC-018); `run`, `grid`, centred master;
  the floating layer.
