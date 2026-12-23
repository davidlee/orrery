# IMP-231: Picker: a text-input panel for the non-tree kinds, so left and right move the query cursor

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

Both picker panels (`pick` and `pick-preview`) capture `left`, `right`, `shift+left` and
`shift+right`. They do it for the tree kind's fold keys (`pick.luau:305`). As a result, in every
other kind (window, context, send, embed, and SL-050's rows kind) the arrow keys never reach the
query input, so you cannot move the text cursor. The user found this in SL-050's VH-1 (2026-12-24).
It predates SL-050.

noctalia gives no way around this inside the script:
- Capture is a static consume decision. The runtime runs off-thread, so `onKey` cannot decline a
  key back to the input (`~/.local/src/noctalia/src/shell/panel/plugin_panel.cpp:132-134`).
- The Luau UI exposes no input cursor control.

## Proposal

Add a third `[[panel]]` that runs the same `pick.luau` without the four arrow captures. This
follows the precedent of `pick-preview`, which is the same script with a different size. Openers
name the panel:
- The tree kind keeps `pick`.
- The text kinds use the new panel: orrery's own commands that open the picker, and the user's
  config `open-picker`.

Open points:
- Whether a preview-width variant is needed too, since `pick-preview` also captures the arrows.
- Where the kind-to-panel choice lives (orrery's openers, or a kind default), so that callers
  cannot pick the wrong panel.

## Links

SL-050 (rows kind; found in VH-1), IMP-230 (another panel-level picker change).
