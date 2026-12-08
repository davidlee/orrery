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
- Stacking is fixed: tiles, floating, pad, pinned. Within a layer it stays by
  focus recency (DEC-182). A window held in two shown layers is shown in the
  higher one; the lower entry is hidden.
- The user's test: what survives a workspace switch and a pad swap is pinned;
  what survives a workspace switch only is a pad; the rest is floating.

## What it needs

- One flag on a context: not in the sequence, so not tidied, not stepped to
  and not published as a workspace. A named context is already never blank
  (`context-blank-p`).
- The display holds the pinned context and the slot. `render` draws one cell
  and records it in `wm-rendered-cell` (`src/wm/wm.lisp:626`); it, hit
  testing, the selection outline and drags must work over a short stack of
  plans.
- IMP-113 first: a focused pad window is held by another context than the
  tiles below it.
- IMP-093 for a pad that holds a group: an overlay shows no tree.
- The saved state gains the flag, the pinned context and the slot.
- REQ-038's completeness clause is kept by hiding the lower entry of a window
  shown twice, not by dropping it.

## Open

- Several displays: ADR-005 gives a context one cell per output, but a pad
  toggled on a second display should show the same windows. Recorded on
  IMP-004.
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
