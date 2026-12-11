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
this slice is its seam plus its first tier. Four records settle the parts that
were open: DEC-252 (where a non-sequence context is stored), DEC-253 (focus is
per window), DEC-254 (own floats and overlay floats shown together, which only
bites in SL-030), DEC-255 (`move-to-context` stays detach-only and says so).

Today `PRESENTED-CELL` is one cell and `CELL-PLAN` one plan. Nine sites outside
their definitions read them, and every one of them means "the cell this pass is
for" (research § Thread 2, finding 1). Composition has to happen **before**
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
2. **The pinned context**: display state naming one context, always shown. No
   visibility flag, no swap, no slot (SL-030).
3. **The composed display plan**, built once before `ARRANGE` and read by
   `ARRANGE`, `RENDER`, `WM-DESIRED-CHROME`, the `HIT-TILE` callers,
   `DRAG-LIVE-IN-P` and the raise path. The nine `PRESENTED-CELL` reads are the
   audit surface; the design decides between "readers take the plan" and
   "`PRESENTED-CELL` becomes a stack", with the research's lean being the
   former.
4. **Floats-only evaluation** for a non-sequence context. `EVALUATE-CELL` and
   `REPLAN` take a cell today, so one of them must take the pair it actually
   uses. The refusal of a tiled arrival belongs to `MOVE-TO-CONTEXT`
   (IMP-122), not to a type.
5. **Per-tier, per-item chrome stacking**, replacing `RAISE-OPERATIONS`' global
   kind buckets. Within a tier, focus recency (DEC-182); a float keeps its own
   rings and bars (DEC-242); ISS-032 is the same defect in the single tier that
   exists today and falls out of the same change. Per-item cell identity stays
   in the chrome, which is what keeps `PRESS-STRIP` honest (research finding 2).
6. **`pin` and `unpin` as config commands** over exported primitives
   (`TOGGLE-FLOATING-IN-CONTEXT` then `MOVE-TO-CONTEXT`), prototyped in
   `~/.config/orrery/init.lisp` (PRD-003). No new transfer verb in `src/`; each
   reach into `orrery::` marks a missing extension point (DEC-223).
7. **Save and restore**: each context's role, the pinned context. The runtime
   keeps no boolean (DEC-252).

## Non-Goals

- The pad slot, its visibility flag, the swap, and focus-on-open. SL-030.
- Bindable per-tier toggles and the socket surface for them. IMP-127.
- Zoom above the tiers. IMP-128: a maximised window still hides the pinned
  tier after this slice, which is a known regression against the eventual
  ruling and must be stated in the design rather than discovered.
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

- **ISS-032** closes with objective 5, or its remainder is recorded against it.
- **IMP-122** carries DEC-255: the stop shape and the account.
- **SL-030** inherits the composed plan, the tier order and the elision rule.
- Still open and pointed at, not solved: IMP-127 (the three toggles), IMP-128
  (zoom), IMP-129 (setters), IMP-033 (rules), IMP-004 (multi-output pads),
  QUE-015 (the word `tier`), QUE-016's remainder (telling float groups apart).
