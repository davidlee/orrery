# IDE-019: Hide an overlay-layer bar while a fullscreen window shows

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Resolved 2026-12-23

Resolved as obsolete; the user agreed. River draws a fullscreen window above
the top layer-shell layer, where noctalia's bar sits by default, so the bar is
already hidden with no orrery code (see below). This idea mattered only for a
bar on the overlay layer, which is not wanted.


From SL-013 design (inq-10, 2026-12-06). River draws a fullscreen window above
the top layer-shell layer and below the overlay layer
(`river/Scene.zig:30-50`, `river/WindowManager.zig:494-516`, river 3f00564).
A bar on the top layer — noctalia's default, `noctalia msg config-get
bar.default.layer` → `'top'` — is covered with no orrery code. A bar on the
overlay layer shows over the fullscreen window.

If an overlay bar is wanted: when fullscreen starts or stops showing on an
output, run a configurable action, defaulting to noctalia's idempotent
`bar-hide` / `bar-show` (not `bar-toggle`). Cost: `bar-hide` releases the
reserved space, which changes the usable area, so the windows hidden behind
the fullscreen one are resized on every fullscreen toggle and focus round
trip.
