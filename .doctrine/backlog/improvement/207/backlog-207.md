# IMP-207: Centre-column command: centre the focused column once, on demand

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Left out of IMP-163. Umbriel binds `column-center` (Mod+C in the user's
umbriel config): centre the focused column now, whatever the camera policy.

Today the camera is a pure function of the plan, the previous camera and the
root's or the style's `:centre` (`strip-camera`, `src/model/plan.lisp`). A
one-shot centring needs a centred rest that outlives later replans: under
`:never` the next replan would follow or clamp it straight back. Umbriel keeps
a `m_centeredRest` flag for this (`scrolling.h`).

## Open

- Where the "centred on request" state lives: the cell beside its camera, and
  what clears it (a focus change, a tree edit, a resize).
- Whether a centred rest may sit beyond the strip's ends, as the `:always`
  policy's does.
