# CHR-036: Chrome input router: one path from a press on chrome to a click, a double click or a drag

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Four items want the same missing primitive, and each would otherwise grow its
own copy of it:

| item | wants |
|---|---|
| IMP-067 | click a tab in a bar → activate its window |
| IMP-068 | wheel over a bar → cycle the active child |
| IMP-118 | bar buttons: minimise, restore |
| IMP-151 | double-click a float's bar → shade it in place |

Nothing in orrery classifies a *click* today. A press on a window's ring starts
SL-012's drag lifecycle (IMP-112), and there is no "press and release with
little motion" notion, no interval, and no second click.

## Three sights onto pointer input, none of them a click

1. **`shell_surface_interaction`** (`/workspace/river/protocol/river-window-management-v1.xml:1705-1726`).
   Fires when a shell surface "has been interacted with beyond the pointer
   merely passing over it", due to a pointer button press *or* a touch/tablet
   tool interaction. It carries **only the shell surface** — no coordinates, no
   button, no timing — and is followed by `manage_start`. DEC-115 keeps it a
   no-op today. It exists because the WM's own shell surfaces *do* receive
   `wl_pointer` directly, but such events "do not necessarily trigger a manage
   sequence and therefore do not allow the window manager to update focus or
   perform other actions in response to the input in a race-free way"
   (`xml:1715-1719`).
2. **`wl_pointer` on the WM's own chrome surface.** Full detail — position,
   button, press and release — but no manage sequence, so a state change races
   the compositor's ordering.
3. **Pointer bindings** (`river_pointer_binding_v1`). Press and release for a
   chosen button anywhere, which is how `drag-under-pointer` is reached; no
   chrome item identity and no press position beyond the seat's.

So the router has to supply what none of the three does — the *item* under the
press, and the *gesture* — and has to decide which sight it reads press and
release from.

## Sketch

- `chrome-hit` (plan, position → item): a pure hit test over the chrome the
  plan publishes — a bar's tab rects, a bar's buttons, a window's rings. Its
  neighbour and precedent is `hit-rect` / `rings-width` from IMP-112, which made
  the drawn rect the pressable area; the seat's pointer position is DEC-120's,
  and the rects are read from the stored plan as DEC-128 reads it.
- A per-seat click record — the last press's time, position and item — on the
  seat, since ADR-002 makes the WM thread the only owner of state. Verdicts:
  click, double click (same item, within an interval), drag (motion beyond a
  threshold, which is the existing lifecycle's to own), and nothing.
- A verdict → action table, so each of the four items contributes an action and
  a trigger rather than a pipeline.

## Open questions

- OQ-1 — **which sight, and where the manage sequence sits.** Sights 1 and 2 are
  the same interaction seen with opposite trade-offs (bare but race-free vs
  complete but racy), and the protocol's own rationale names that tension.
  Reading press and release from sight 2 while committing the consequence
  through a no-op manage sequence is one answer; using sight 1 for commitment
  and sight 2 only for position/timing is another.
- OQ-2 — **where the thresholds live**: `click-slop` and `double-click-interval`
  as style values (so config can tune them) or as constants. The drag lifecycle
  already has a motion threshold; reuse it rather than adding a second.
- OQ-3 — **what a single click does.** If a click on a window's ring means
  nothing, the double click is detectable without a deferred-action problem. If
  a click focuses, the second click must cancel the first's action, which needs
  a timer the WM does not have yet.
- OQ-4 — **touch and tablet.** `shell_surface_interaction` covers them; a router
  built only on button numbers does not. Decide whether that is out of scope.

## Boundaries

This item does not build any of the four features. It owns the hit test, the
gesture verdict and the seat's click state; IMP-067's tab hit-testing becomes an
instance of `chrome-hit` rather than a parallel implementation, and IMP-118's
buttons and IMP-151's shade action are consumers.

Precedent worth reading first: DEC-115 (the no-op), DEC-120 (pointer position),
DEC-128 (input read from the stored plan), DEC-129 (take-focus).
