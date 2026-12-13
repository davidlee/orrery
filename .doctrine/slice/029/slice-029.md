# A pinned context shown over the current context: one composed display plan, drawn through floats only

## User Impact

A window can be pinned. It leaves the context it was in, floats in a pinned
context, and is drawn over whatever context is current: after a workspace
switch, over a context created later, always. `unpin` gives it back, and when
the current context already holds it the window simply stays where it is shown
(DEC-255). While pinned it takes focus and clicks like any other window, and it
survives tidy because it is not in the sequence.

## Context

RFC-003 §1, §2.2 and §2.4 hold the model; IMP-114 is the mechanism item and
this slice adds the display stack and its pinned tier. DEC-252 (where a non-sequence
context is stored), DEC-253 (focus is per window), DEC-254 (own floats and
overlay floats shown together, which only bites in SL-030) and DEC-255
(`move-to-context` stays detach-only and says so) fixed the model before the
design. The design inquiry settled the mechanism in DEC-256 to DEC-268.
DEC-270 separates the current context's tiles and floats into two tiers, and
DEC-271 defines how maximisation works across them.

Today `PRESENTED-CELL` is one cell and `CELL-PLAN` one plan. Nine sites outside
their definitions read them, and every one of them means "the cell this pass is
for" (research § Thread 2, finding 1). That count covers `src/wm/` only:
`src/commands/commands.lisp` has about 20 more, which objective 9 audits.
Composition has to happen before
`ARRANGE` sends anything: it emits `:propose` dimensions and zoom states per plan, so two
plans arranged independently contradict each other inside one manage sequence.

DEC-094 already delivers the visibility half: a window with no entry in the
plan the applier reads is hidden, so a tier that is not drawn needs no new hide
rule.

## Scope & Objectives

1. **Non-sequence contexts by storage** (DEC-252). Overlay contexts live outside
   `WM-CONTEXTS`, which keeps meaning the sequence. `ALL-CONTEXTS` is the union
   the membership readers take: `WINDOW-CONTEXTS`, `CELL-CONTEXT`,
   `CHECK-CONTEXT-MEMBER`, `FIND-CONTEXT` by identity or name, `CONTEXT-BY-ID`,
   `CONTEXT-CELLS`, and save. The sequence serves `CURRENT-CONTEXT`,
   `CONTEXT-SEQUENCE`, `LAST-VISITED-CONTEXT`, the positional branch of
   `FIND-CONTEXT`, `TIDY-CONTEXTS`, and workspace publication. `REMOVE-CONTEXT`
   requires a sequence member.
2. **The pinned context**: one overlay context carrying the role `:pinned`
   (DEC-258), named by the display and always shown. Membership is the overlay
   list's, what is shown is the display's. No visibility flag, no swap, no pad
   slot (SL-030).
3. **The display** stacks the current context's tiles, its own floats, and the
   pinned context's floats, bottom to top. Each tier has a cell, a layer, the
   plan for that layer and the windows it holds (DEC-270). The topmost tier holding
   a window owns it, and lower tiers' plans omit it. `ARRANGE`, `RENDER`,
   `WM-DESIRED-CHROME`, the raise path, strip presses and drags read it. It is
   composed from the stored plans when read, never stored. `PRESENTED-CELL` keeps
   meaning the current context's cell. Before composition, a cell applies zoom to
   a window its tiers own. Maximising a tile leaves the cell's floats drawn above
   it. Maximising a float hides the other floats in its tier (DEC-259, DEC-271).
4. **Floats-only presentation** for a non-sequence context (DEC-257). The
   display uses the cell's floating tier. The cell is evaluated whole and its
   stored plan still accounts for every window it holds (REQ-038).
   No new code path writes an overlay's tree, `MOVE-TO-CONTEXT` refuses a
   tiled arrival there, and restore warns rather than refuses.
5. **Per-tier chrome, stacked** (DEC-260). Chrome is derived once per tier, with
   that tier's own plan and its own cell for a strip press, and concatenated in
   tier order; within a tier the kind order and focus recency stand (DEC-182)
   and a float keeps its own rings (DEC-242). A tier above one
   showing a fullscreen window draws no chrome. The interaction outlines keep one
   owner and are raised above every tier, so `RAISE-OPERATIONS` splits into the
   stack and the outlines rather than growing a notion of a tier. Pairing is by
   construction, and a press
   on a strip names the cell its tier was drawn from.
6. **Focus across tiers** (DEC-261). The seat records the cell that has the
   keyboard. A focus action resolves its window to the topmost shown cell holding
   it, and ends the seat's gesture when that moves the keyboard to another cell.
   A window a higher tier holds counts for neither the focus of the cell below nor
   what its layout opens, and a strip press naming one opens the fold on another.
   A focused pin keeps the keyboard across a context switch. A departure falls
   back to the next window the seat remembers in its active cell, then to the base
   (DEC-263). Only the primary seat is guaranteed a window its layout shows; the
   rest is IMP-144. No focus-on-pin anywhere.
7. **`pin` and `unpin` as config commands** over exported primitives
   (`TOGGLE-FLOATING-IN-CONTEXT` then `MOVE-TO-CONTEXT`), prototyped in
   `~/.config/orrery/commands.lisp` (PRD-003). No new transfer verb in `src/`; each
   reach into `orrery::` marks a missing extension point (DEC-223).
8. **Save and restore** (DEC-262). The role joins the facts every context
   carries, so the file keeps one contexts list; the format becomes 3 with no
   migration, costing one fresh start under DEC-194. Restore partitions in file
   order, keeps the first pin, reports each demoted duplicate pin or unknown
   role by context id, keeps the first genuine sequence context current, makes a
   blank base when none survives, checks ordinals among sequence contexts only,
   and lands base focus on the first remembered window actually drawn in the
   base.
9. **Commands with a pin focused.** The keyboard reaches and leaves the pinned
   tier (DEC-264): `switch-window` and `focus-last` span the windows the
   seat remembers in both shown cells, `focus-other-layer` cycles tiles, own
   floats and pins, and a new command toggles between pin and base. The pinned
   context never becomes current (DEC-265,
   narrowing DEC-252): sequence operations and `close-context` refuse it, and
   `focus-window` focuses a pin in place. Context-moving commands take the
   context that shows the focused window as their source (DEC-266), and
   `toggle-floating` unpins into the current context as a tile (DEC-268). CHR-032's
   re-audit of the command sites, and the tests it lists, land here.

## Non-Goals

- The pad slot, its visibility flag, the swap, and focus-on-open. SL-030.
- Bindable per-tier toggles and the socket surface for them. IMP-127.
- Fullscreen policy beyond the existing river behavior. A fullscreen window
  still covers every tier. IMP-128 keeps the fullscreen work and polish.
- Window rules for pinning by app id. IMP-033.
- Multiple outputs (IMP-004), tiled composition (IDE-024), floating containers
  (IMP-093), promoting the config commands into `src/`.

## Summary

The display has three tiers. The pinned tier has no visibility flag.
Done means a pinned window is drawn once over every context, in the higher
tier, with its own chrome above the base context's; a click on it focuses it; a
workspace switch keeps it; tidy and the workspace list never learn it exists;
it comes back after a restart; and `unpin` reports which outcome it took.
Green means: the unit and integration suites, `lint` with zero warnings, and the
default-perturbation run (POL-002). The headless run the design describes
passes against a real river.

## Follow-Ups

- **QUE-016** gains two gaps this slice names and does not solve: floats draw no
  chrome bar at all, and a `[pin]` label for a pinned float group needs a bar
  subject convention.
- **IMP-122** is done: `MOVE-TO-CONTEXT` reports its outcome (DEC-269), which
  objective 7's `unpin` reads.
- **SL-030** inherits the display, the tier order and the ownership rule.
- Further work includes IMP-127 (the three toggles), IMP-128 (fullscreen),
  IMP-129 (setters), IMP-033 (rules), IMP-004 (multi-output pads),
  IMP-144 (a second seat's focus), QUE-016's remainder (telling float groups apart).
