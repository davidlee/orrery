# IMP-117: Minimise a window to its bar: honour the client request, advertise the capability, key and click

<!-- Backlog item body — context, detail, links. This prose is free-form and is
     never structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

Resolved as done. Evidence: SL-036 done; client request honoured (src/wm/membership.lisp:52-65, src/river/river.lisp:127-131) [read]; `:minimize` advertised (src/wm/wm.lisp:543-548; test t/cell.lisp:1402) [read]; default keys bind minimise/restore-last (src/commands/keymaps.lisp:167-171) [read]; bar clicks restore and double-click minimises (SL-036 commits 00b2d751f, 5600db59b) [read].


## What it is

A minimised window is hidden and represented by its bar; restoring it puts it
back where the layout says. Two directions:

- **user → window**: a key and a mouse action (a bar button, IMP-118) minimise
  and restore.
- **window → WM**: a client asks to be minimised (xdg-shell `set_minimized`) and
  the WM decides. River forwards the request as the `minimize_requested` event
  (`protocol/river-window-management-v1.xml:994`): "the window manager is free to
  ignore this request, hide the window, or do whatever else it chooses."

## Mechanism: what already exists

| piece | where |
|---|---|
| `river_window_v1.hide` / `show` | `river-window-management-v1.xml:476`, `:489` — "hides any window borders and decorations as well"; render-sequence only |
| `capabilities.minimize` (value 8, the enum at `:773-777`) | `xml:780-796` — a WM that ignores minimise must not advertise it |
| `minimize_requested` event | `xml:994`, followed by a `manage_start` |
| orrery advertises only `:fullscreen` (+ `:maximize` under `*client-maximize*`) and ignores minimise | DEC-156, `src/wm/wm.lisp:430-434` |
| DEC-156's own consequence | "a later slice that honours minimise or the window menu adds its bit here" |

So `hide` is the compositor-side mechanism, and the capability bit plus the
event handler are the two things orrery lacks. Nothing needs a protocol change.

## The model question, and why IDE-021 owns half of it

IDE-021 settled that an accordion's folded windows are hidden: "a folded child's
placement is not visible, and its strip is chrome drawn over its tile. No window
is mapped at strip height." A minimised window is the same state reached from a
different trigger.

That argues for **one** mechanism, not two: a per-window mark that the rule and
the chrome both read (the shape SL-013 used for the zoom marks, kept in
restart-state by DEC-193). If the accordion lands first, minimise is the mark
plus a command plus the capability bit; if minimise lands first, the accordion
reads the same mark.

## Questions

- **Which bar does it minimise to?** Under `tabbed` the window is already one tab
  of a container bar. Under a non-tabbed rule there is no bar until IMP-116 — so
  this item's stated behaviour ("to their bar") presupposes it.
- **Focus.** A hidden window must not hold focus unseen (the RSK-001 family).
  When the focused window is minimised, who takes focus — the next sibling by
  focus history, or nothing?
- **Restart.** The mark belongs in restart-state with the zoom marks; a restored
  session must not adopt a hidden window as visible.
- **A container's minimise.** The mark is per window, but a subtree can be
  minimised from its bar; is that the same operation repeated, or a state on the
  container?
- **Client-initiated timing.** `minimize_requested` arrives before a manage
  sequence; a hidden window still gets a placement (invisible), so the
  adoption path must not propose dimensions to a hidden window and then unhide.
- **Mouse.** Click the bar to restore, like clicking a tab (IMP-067); the button
  itself is IMP-118.

## Related

- IMP-116 — the bars a window minimises to (hard prerequisite).
- IMP-118 — the minimise button and its state.
- IDE-021 — folded strips; the same hidden state.
- SL-013, DEC-154, DEC-193 — zoom marks and how per-window facts survive a restart.
- DEC-156 — the capability list this item amends.
