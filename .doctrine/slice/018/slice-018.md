# Move a container, with every window in it, to another context

## Context

`move-window`, `move-to-{next,previous}-context` and `carry-to-{next,previous}-context`
(IMP-098) move one window between contexts. When a container is outlined
(`select-parent`), they still move only the focused window. Inside a context,
the movement verbs already act on the outlined container (DEC-158, SL-014).
Across contexts they do not, so the user can select a pane and see it, but
cannot send it to another context in one action (the i3 idiom "focus parent,
move container to workspace").

The difficulty is that context membership is per window (REQ-007, ADR-005):
each context's cell holds windows, and a container is structure local to one
cell's tree. Moving a container means moving a subtree between two trees.

```
source cell              destination cell
share-h                  share-h
├─ a                     └─ y
└─ share-v  ◄ outlined
   ├─ b
   └─ c                  → share-v (b, c) arrives as one child
```

Origin: IMP-077. IMP-077 lists four shapes; the one taken into design is
**cut and graft**: the subtree leaves the source tree and enters the
destination tree as one child, with its rule, params and weights. The
container leaves the source, so it can keep its id: there is no copy, and no
id exists twice.

## Scope & Objectives

- The cross-context move verbs act on the outlined container when there is
  one, else the focused window, by the same resolver as DEC-158:
  `move-to-next/previous-context` and `carry-to-next/previous-context`.
  `move-window` stays window-only (DEC-212); the attach commands stay on the
  focused window (DEC-215).
- The outlined container is cut from the source tree and grafted into the
  destination tree, structure kept.
- Each window in it leaves the source context and joins the destination
  context, with the same per-occurrence state a single-window move carries
  today (marks; DEC-153).
- Carry focuses, in the destination, the window that was focused, and keeps
  the moved container outlined there (DEC-213, DEC-214).
- Windows the destination already holds stay where they are (DEC-210); only
  the commanding seat's history gains the arrivals (DEC-216).

Design must settle:

1. **Landing position.** Where the grafted subtree enters the destination
   tree: the entry policy for a window (`entry-position`,
   `*new-window-policy*`), generalised to a subtree, or something else.
2. **Overlap.** A window in the subtree that the destination already holds
   (REQ-007 attaches windows to several contexts). A window may not appear
   twice in one cell.
3. **The source after the cut.** What remains when the subtree leaves:
   emptied or one-child parents, the stale plan, the hint, every seat's
   occurrences and focus in the source cell.
4. **Floating windows.** Whether a container can hold floating occurrences,
   and if not, confirm none are involved.
5. **Container identity.** Whether keeping the id across cells is sound
   (DEC-090: ids are opaque, compared with `equal`; IMP-058: the selection
   names its container by id; SL-017's restore keeps ids).
6. **Selection after the move.** Whether the outline survives in the
   destination (carry), and what the source's selection becomes.

## Non-Goals

- Attaching a container to another context as well (`attach-to-…` on a
  container). A follow-up if wanted.
- Moving to a context named by designator (IMP-074).
- Directional container swap within a context (IMP-076's remaining half).
- Panes as a context-level concept (IDE-003).
- Floating containers.

## Summary

Make "select a pane, send it to another context" work, keeping its layout,
for both the stay-behind and the follow verbs.

Affected surface: `src/wm/context.lisp` (`move-container-to-context`),
`src/wm/cell.lisp` (computing a tree apart from storing it, so both cells'
trees are stored together), `src/model/tree.lisp`
(`remove-window` renamed `remove-item`; no new tree edit),
`src/model/focus-history.lisp` (arrival order), `src/model/selection.lisp`
(the outline after carry), `src/commands/commands.lisp` (the four move and
carry commands), tests in `t/context.lisp`, `t/tree.lisp`,
`t/focus-history.lisp` and `t/selection.lisp`, one headless case.

Risks:

- Overlap and focus repair in the source cell are where bugs hide; the
  single-window path already took several decisions (DEC-104, DEC-153).
- SL-017 (restore across an orrery restart, in design) relies on container
  ids; a container moving between cells must not break that.

Verification: unit tests per design decision (pure where possible, per
STD-002); one headless case showing the windows hidden in the source and
shown in the destination with the structure kept; `just test`, `just lint`
(0 warnings, POL-001), `just integration`, `just perturb` (POL-002).

## Follow-Ups

- `attach-to-…` on a container.
- IMP-076 directional container swap.
