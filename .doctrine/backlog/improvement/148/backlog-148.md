# IMP-148: Promote the preview prototype's reaches: window identifier and size, boxes, output rect

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-13 from IMP-147's preview prototype, at the user's direction:
track it as part of a general sweep of the config's reaches, tied to the API
surface review (CHR-030: config in its own package, each `::` reach filed as
a gap; IMP-130: the command surface as UX).

**What the prototype reaches** (`~/.config/orrery/init.lisp`, IMP-147
§ "Prototype: composed previews" and § "Wallpaper"):

| config form | reach | promote as |
|---|---|---|
| `windows-with-identifier` | `orrery.commands::window-item`, `window-identifier`, `window-size` | `identifier`, `width`, `height` on the `windows` query |
| `preview-boxes` (`box-items`, `rect-fields`) | `fresh-plan` per context, plan windows and container entries | boxes on `tree` (each container's rect, each window's rect) and on `contexts` (the area); overlaps IMP-146 (structured tree fields) and IMP-073 (window geometry) |
| `preview-boxes` | `orrery.wm::laid-out-output`, `orrery.wm::output-rect` | the output's rect, e.g. an `outputs` query; IMP-004 (several outputs) bears on its shape |
| `contexts-with-recency` | `orrery.wm::wm-contexts`, `orrery.commands::context-item` | `recency` on `contexts` (from IMP-139) |

**Open for the design.**

- Boxes for contexts off screen come from a fresh plan evaluated on request
  (only the cell on screen keeps a stored plan). Whether a query should
  evaluate plans, and what that costs over every context, is a question for
  the query's design.
- Rects are in logical pixels; captures matched at output scale 1 only.
- Once promoted, the config forms are retired and the plugin reads the
  shipped queries.
