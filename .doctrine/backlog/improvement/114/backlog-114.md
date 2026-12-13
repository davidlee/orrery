# IMP-114: Display overlays: a pinned layer and one pad slot, shown through floats only; contexts outside the sequence

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-08 from the RFC-003 interrogation (its Outcome section).
Pencilled in by the user as the working model, not final. The mechanism behind
IDE-015 (scratchpads) and IDE-017 (sticky windows).

```
display
  pinned layer     a context, shown through its floats only, always
  pad slot         0 or 1 context, shown through its floats only
  current context  tree and floats            <- the sequence, as today
```

## The model

- A context owns its floating layer; floating a window does not change which
  context it is in (ADR-005 and DEC-180, unchanged).
- A pad and the pinned layer are contexts outside the workspace sequence.
  Only their floats are shown as an overlay. Showing one pad hides the pad
  that was in the slot.
- Pin, unpin, send to a pad and restore from a pad are the existing move
  between contexts. There is no pinned or scratchpad flag on a window.
- Stacking is fixed (revised 2026-12-10, user): **tiles, floating, pinned,
  pad**. Within a layer it stays by focus recency (DEC-182). A window held in
  two shown layers is shown in the higher one; the lower entry is hidden. The
  pad is above the pin because the pad is what was just summoned and must be
  usable; the pin returns when the pad closes or is hidden.
- Each overlay layer is a pair — the context to read floats from, and a flag
  saying whether it is drawn. This item carries the flag as an input to the
  composed plan (always true until IMP-127 ships the toggles); hiding is not
  closing, so the pad slot keeps its context.
- **Pinning sets the flag; sending to a pad does not** (user, 2026-12-10): a pin
  that is not visible is not a pin, while a pad is often a stash. So `pin`
  writes slot and flag, `send-to-pad` writes the slot alone, and `show-pad` is
  the command that writes the flag.
- The user's test: what survives a workspace switch and a pad swap is pinned;
  what survives a workspace switch only is a pad; the rest is floating.

## What it needs

- One flag on a context: not in the sequence, so not tidied, not stepped to
  and not published as a workspace. A named context is already never blank
  (`context-blank-p`).
- The display holds the pinned context, the slot and the layer flags (see the
  pair model above). `render` draws one cell
  and records it in `wm-rendered-cell`; it, hit testing,
  the selection outline and drags must work over a short stack of plans. Each
  of `arrange`, `wm-desired-chrome`, `render`, `wm-rendered-cell` and
  `drag-live-in-p` reads `(presented-cell wm)` and one `cell-plan`, so the
  composition has to happen before all of them — see the seam below. Two more
  sites take the presented cell through a pass default and belong to the same
  work: `write-float-box`'s `plan-inputs` read (so a window shown by a second
  cell is written with the presented cell's area and style — SL-025's
  `edit-float-box` refuses the NIL case but leaves this one) and `split`'s
  `set-hint`, which targets `(presented-cell)` while its own float check is
  cell-blind.
- IMP-113 first: a focused pad window is held by another context than the
  tiles below it.
- IMP-093 for a pad that holds a group: an overlay shows no tree.
- The saved state gains the flag, the pinned context and the slot.
- REQ-038's completeness clause is kept by hiding the lower entry of a window
  shown twice, not by dropping it.

## Open

- Several displays: a context has one cell today (DEC-093); ADR-005's cell per
  output is IMP-004's work. Until then a pad on a second display is the same
  cell evaluated in another area, and the user's leaning is a pad open on at
  most one output. Recorded on IMP-004.
- IMP-094's open point about a pinned window's box.
- Whether toggle, pin and sweep are first tried in the user's config
  (PRD-003), once the slot and the flag exist.
- A tiled pad, and showing a whole context (its tree too) as an overlay, were
  considered and set aside by the user: jumping to the context and sending
  tiles covers the use. See IDE-024 for tiled composition.

## Workspace protocol

Checked against river-workspace-v1 (river's `workspace` branch,
`protocol/river-workspace-v1.xml`): a workspace is in one group, a group has a
set of outputs, and a workspace's state is a set of active, urgent and hidden.
Sequence contexts stay the published workspaces in one group, as IMP-062 built
it. A pad or pinned context is not published; `hidden` is there if a bar
should ever know of one. Nothing in the protocol expresses an overlay, and
nothing here needs it to.

## Ruling, 2026-12-10 (RFC-003 review)

### Mechanism

- Pin, unpin, send to a pad and restore are `move-to-context` on a **floating**
  entry. The function already carries the layer — its docstring says "its whole
  occurrence: its marks and whether it floats" — so no new mechanism is needed.
- A pin or send on a tiled window floats it in the source context, then moves
  the float (user). `toggle-floating-in-context` already takes a named context
  and lifts the box from that context's rule plan, so **this item ships no
  transfer command**: the composition is a config command over exported
  primitives (RFC-003 §2.2), and promoting it, if it proves itself, is a
  separate backlog item (`PRD-003`).
- Consequently this item's seam is state and resolution only: the non-sequence
  flag, the pinned context, the pad slot, the composed display plan, and the
  accessors a config command needs to name them.
- Unpin with the current context already holding the window is **detach-only**
  by design: the window leaves the pinned context and keeps its occurrence
  here. IMP-122 makes that outcome said, not silent; it must not become a
  no-op.
- A pad or pinned context is floats-only at the **data boundary**: a move into
  it refuses a non-floating arrival (IMP-122). Otherwise a tile arrives where
  nothing draws it, and `toggle-floating` inside a pad would move the window
  into the pad's tree and make it vanish. Refuse it there, or eject the window
  to the current context: decide by trying it in the config.
- A context that shows its floats only cannot hold a tree, which is why
  IMP-093 (a floating container) is a prerequisite for a pad that holds a
  group, and not for a pad of single windows.

### The display seam

Elision produces **one composed display plan**, and every consumer reads it:
`arrange`, `render`, `wm-desired-chrome`, the callers of `hit-tile`,
`drag-live-in-p`, `raise-operations`. Arranging two plans independently would
send contradictory dimensions and zoom states in one manage sequence, so the
composition happens before arrange rather than at render.

### Chrome

- Stack per layer, then per float within the floating layer. ISS-032 is the
  same defect in the one layer that exists today.
- A window held in two shown layers is shown once, in the higher layer; the
  lower entry is hidden, not dropped (REQ-038).

### Focus

- A pad takes focus when it is shown (user).
- A workspace switch with a pinned window focused keeps focus in the pinned
  layer (user).
- A click records the **shown** cell, not the current one. `click-focus`
  (`src/wm/seat.lisp:101`) reads `(current-cell)`; filing a click on an overlay
  window against the current cell is the elision-feedback bug c4 found.
- A click on a pad's strip must not be dropped by `press-strip`'s
  `(eq cell (current-cell wm))` guard (`:129`). IMP-113 classifies both sites.

### Governance

- **DEC-115** ("a click focuses its window in the current cell") is true today
  and becomes false once an overlay is shown. Do not revise it now: this slice
  carries the superseding decision, and it lands with the code.
- **ADR-005** holds until IMP-093 makes a cell a forest; IMP-093 carries that
  revision as an entry criterion.
- **PRD-001** reachability: a window held only by a hidden pad is neither an
  orphan nor shown. **REQ-038** completeness: two shown layers holding one
  window are complete because the lower entry is hidden, not dropped.
- **Vocabulary**: a level of the display stack needs a word that is not
  PRD-002's `layer` (QUE-015).

### Two halves

One item, two units of work:

- **Seam** (a slice): the non-sequence flag, the pinned context and the slot in
  the saved state, the composed display plan and its consumers, floats-only
  elision, per-layer chrome.
- **Policy** (config first, PRD-003): the pin, unpin and pad verbs, focus on
  open and on switch, `toggle-floating` inside a pad, sweep, and whether a
  pad's floats show beside the current context's (QUE-016). Prototype these in
  `~/.config/orrery/init.lisp`; each reach into `orrery::` marks a missing
  extension point (DEC-223).

## Note, 2026-12-11 (split; SL-029 and SL-030)

The seam half is now two scoped slices, in order:

- **SL-029** — non-sequence contexts by storage, the composed display plan,
  floats-only evaluation, per-tier chrome, and the **pinned tier** as its first
  and only tier. `pin` and `unpin` stay config commands, as this item's ruling
  requires.
- **SL-030** — the **pad slot**, its visibility flag (carried, always true), the
  swap, focus on summon, and REQ-017's acceptance.

Four records settle what the model left open: `DEC-252` (a pad is a context in
every structural respect, stored **outside** `WM-CONTEXTS`, with `ALL-CONTEXTS`
the union the membership readers take), `DEC-253` (§7.1: focus is per window, so
a switch never moves focus onto a hidden occurrence), `DEC-254` (own floats and a
pad's floats shown together), `DEC-255` (`MOVE-TO-CONTEXT` stays detach-only and
says so).

The policy half stays here, unchanged: `toggle-floating` inside an overlay,
sweeping a pad, the focus rules beyond §2.5, and whether any of the config
commands are promoted into `src/`. `IMP-127` (the three visibility toggles) is
the third slice after SL-030; `IMP-128` (zoom above the tiers) is untouched by
both and is a known regression until it lands.

## Sequencing (2026-12-12, user; path)

The `after` edges on IMP-093 and IMP-033 are removed: SL-029 and SL-030 run
without them. Until IMP-093 lands a pad holds single floats, not groups; until
IMP-033 lands a pad and the pin are filled by hand. RFC-003 §3 holds the order.

## Status, 2026-12-14 (SL-029 reconcile, RV-147)

The pinned-layer half is delivered by SL-029: the pinned context lives outside
the sequence (DEC-252), it is never current (DEC-265), and it is drawn as the top
tier (DEC-267, DEC-270). SPEC-001 and PRD-002 now describe it (REV-031). The pad
slot is still open and belongs to SL-030, so this item stays `started`.
