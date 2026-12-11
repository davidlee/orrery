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
this slice is its seam plus its first tier. DEC-252 (where a non-sequence
context is stored), DEC-253 (focus is per window), DEC-254 (own floats and
overlay floats shown together, which only bites in SL-030) and DEC-255
(`move-to-context` stays detach-only and says so) fixed the model before the
design. The design inquiry then settled the mechanism in DEC-256 to DEC-266, so
the objectives below state decisions rather than choices.

Today `PRESENTED-CELL` is one cell and `CELL-PLAN` one plan. Nine sites outside
their definitions read them, and every one of them means "the cell this pass is
for" (research § Thread 2, finding 1). That count covers `src/wm/` only:
`src/commands/commands.lisp` has about 20 more, which objective 9 audits.
Composition has to happen **before**
`ARRANGE`: arrange emits `:propose` dimensions and zoom states per plan, so two
plans arranged independently contradict each other inside one manage sequence.

DEC-094 already delivers the visibility half: a window with no entry in the
plan the applier reads is hidden, so a tier that is not drawn needs no new hide
rule.

## Scope & Objectives

1. **Non-sequence contexts by storage** (DEC-252). Overlay contexts live outside
   `WM-CONTEXTS`, which keeps meaning the sequence. `ALL-CONTEXTS` is the union
   the membership readers take: `WINDOW-CONTEXTS`, `CELL-CONTEXT`,
   `CHECK-CONTEXT-MEMBER`, `FIND-CONTEXT`, `CONTEXT-BY-ID`, `REMOVE-CONTEXT`,
   save. Sequence readers are untouched by construction: `CURRENT-CONTEXT`,
   `CONTEXT-SEQUENCE`, `LAST-VISITED-CONTEXT`, `CONTEXT-CELLS`, the positional
   branch of `FIND-CONTEXT`, `TIDY-CONTEXTS`, workspace publication.
2. **The pinned context**: one overlay context carrying the role `:pinned`
   (DEC-258), named by the display and always shown. Membership is the overlay
   list's, what is shown is the display's. No visibility flag, no swap, no pad
   slot (SL-030).
3. **The composed display plan**, built once before `ARRANGE` and read by
   `ARRANGE`, `RENDER`, `WM-DESIRED-CHROME`, the `HIT-TILE` callers,
   `DRAG-LIVE-IN-P` and the raise path. The nine `PRESENTED-CELL` reads are the
   audit surface and each takes the composed plan (DEC-256): one pure
   composition over the visible tiers' already-zoomed plans, hiding a lower
   entry whose window is drawn above it, and keeping each tier's plan because
   chrome is paired per tier. `PRESENTED-CELL` keeps meaning the cell the coming
   pass is for and stays what `ARRANGE` evaluates. Zoom is resolved inside a tier
   before composition, so a maximised window hides its own tier only (DEC-259).
4. **Floats-only presentation** for a non-sequence context (DEC-257). The
   composition withholds the tree, so an overlay draws its floating list and
   nothing else; the tree stays possible for an overlay that later wants one.
   No new code path writes an overlay's tree, `MOVE-TO-CONTEXT` keeps refusing a
   tiled arrival (IMP-122), and restore warns rather than refuses.
5. **Per-tier chrome, stacked** (DEC-260). Chrome is derived once per tier, with
   that tier's own plan and its own cell for a strip press, and concatenated in
   tier order; within a tier the kind order and focus recency stand (DEC-182)
   and a float keeps its own rings (DEC-242). The interaction outlines keep one
   owner and are raised above every tier, so `RAISE-OPERATIONS` splits into the
   stack and the outlines rather than growing a notion of a tier. Pairing is by
   construction, which makes ISS-032 impossible rather than fixed, and a press
   on a strip names the cell its tier was drawn from.
6. **Focus across tiers** (DEC-261). The seat points at the tier that owns the
   keyboard. A focus action resolves its window to the drawn occurrence through
   the composed display, raises it in that cell's history and points the seat
   there; `SEND-FOCUS` and the focus ring read the drawn occurrence;
   `ENTER-CONTEXT` keeps the focused window across a switch when its pinned
   occurrence stays drawn; `FOCUSED-WINDOW` and the command readers take the
   seat's resolved focus. A departure falls back per seat against what is drawn
   in the active tier, and to the base only when nothing there is drawn
   (DEC-263). No focus-on-pin anywhere.
7. **`pin` and `unpin` as config commands** over exported primitives
   (`TOGGLE-FLOATING-IN-CONTEXT` then `MOVE-TO-CONTEXT`), prototyped in
   `~/.config/orrery/init.lisp` (PRD-003). No new transfer verb in `src/`; each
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
   tier (DEC-264): `switch-window` and `focus-last` span every window drawn,
   `focus-other-layer` cycles tiles, floats, pinned, and one new command toggles
   between pin and base. The pinned context never becomes current (DEC-265,
   narrowing DEC-252): sequence operations and `close-context` refuse it, and
   `focus-window` focuses a pin in place. Context-moving commands take the
   context that shows the focused window as their source (DEC-266). CHR-032's
   re-audit of the command sites, and the tests it lists, land here.

## Non-Goals

- The pad slot, its visibility flag, the swap, and focus-on-open. SL-030.
- Bindable per-tier toggles and the socket surface for them. IMP-127.
- Zoom above the tiers. IMP-128 keeps the fullscreen half and the polish: a
  maximised window hides its own tier only (DEC-259), while a fullscreen window
  still covers the pin because that is river's request.
- `toggle-floating` run on an overlay window. IMP-114's alternative (move it
  into the current context's tree) is to be tried in the config first.
- Window rules for pinning by app id. IMP-033.
- Multiple outputs (IMP-004), tiled composition (IDE-024), floating containers
  (IMP-093), promoting the config commands into `src/`.

## Summary

The seam is proven on the cheapest policy: one tier, always shown, no flag.
Done means a pinned window is drawn once over every context, in the higher
tier, with its own chrome above the base context's; a click on it focuses it; a
workspace switch keeps it; tidy and the workspace list never learn it exists;
it comes back after a restart; and `unpin` reports which outcome it took.
Green means: the unit and integration suites, `lint` with zero warnings, and the
default-perturbation run (POL-002). ISS-032's witness joins the suite; the
pinned tier is the first case where a float and its chrome must not be separated
by another float.

## Follow-Ups

- **ISS-032** is subsumed by objective 5's construction; close it when that
  objective lands.
- **QUE-016** gains two gaps this slice names and does not solve: floats draw no
  chrome bar at all, and a `[pin]` label for a pinned float group needs a bar
  subject convention.
- **IMP-122** carries DEC-255: the stop shape and the account, and it is a
  prerequisite for objective 7's promised `unpin` outcome report — until it
  lands the report can only speak for the outcomes DEC-255 already settles.
- **SL-030** inherits the composed plan, the tier order and the elision rule.
- Still open and pointed at, not solved: IMP-127 (the three toggles), IMP-128
  (zoom), IMP-129 (setters), IMP-033 (rules), IMP-004 (multi-output pads),
  QUE-015 (the word `tier`), QUE-016's remainder (telling float groups apart).
