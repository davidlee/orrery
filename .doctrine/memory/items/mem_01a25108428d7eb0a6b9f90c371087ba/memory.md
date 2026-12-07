There is no "render now" request in river-window-management-v1. The only wake the WM can initiate is `manage_dirty`, which buys a whole sequence:

    manage_dirty → manage_start → (manage_finish) → render_start → (render_finish)
                 → river applies the scene → page flip at the next output frame

Two properties make a frame loop a clock problem, not a counter problem:

1. `manage_dirty` sets `dirty_lazy` and adds one idle callback, so several requests before the sequence starts collapse into one. Counting ticks to advance an animation would then lose time unevenly.
2. `Output.renderAndCommit` is driven by the output frame event and returns early unless `scene_output.needsFrame()`, so pushing faster than the refresh is harmless but entirely wasted; the last frame wins.

Consequence for orrery: read a monotonic clock inside `manage` (or post the tick as the time), compute the frame plan from `(motions, now)`, and re-arm while any motion is live. Already the codebase's pattern for other async work: post a closure with `orrery.session:send`, then `send-manage-dirty`. See IMP-103.

`wp_presentation` is advertised as a global, so real vblank timestamps are obtainable — but only for content that is actually presented. Without a mapped surface of our own the loop is open-loop; `set_presentation_mode(async)` exists and tears.
