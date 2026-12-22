# IMP-161: Scrolling affordance: make it obvious the layout is a horizontal strip

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Out of date in the text below:** "camera teleports" is stale (SL-037 eased it); "whether a centring camera (IMP-163) settles it" is answerable now. Config stopgap unverifiable (`~/.config/orrery` absent in jail).

RFC-006 priority 2. Nothing in the current strip says there is more content
off-screen: the camera teleports the focused column a margin inside the
viewport edge and `camera-within` keeps a fitting strip flush left, so a
strip of columns that happen to fit looks like an ordinary tiled layout. The
user asked for a way to make it obvious the layout is scrolling — a better
camera would do that, with a config stopgap in the meantime.

## Open

- What the cue is: a partially visible neighbouring column, a gap or gutter
  mark, an indicator in chrome, or motion of the camera.
- Whether a centring camera (IMP-163) settles it, leaving no separate cue.
- What the config stopgap is, once the user has it (record it here per the
  prototype rule).
