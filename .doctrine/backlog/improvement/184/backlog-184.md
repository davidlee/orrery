# IMP-184: Drags in the scrolling strip: reach off-screen columns, prepend and append at the viewport's ends

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split out of RFC-007's Q7 (the user, 2026-12-18): "go option 1 now, backlog #3 as
a cohesive story to pick up later". RFC-007 drops in the scrolling strip by its
one rule (nearest edge through the `run-h` root's `:beside` handler). What that
leaves out, as one story:

- **Reaching an off-screen target.** During a tile drag the camera holds still
  (DEC-334, narrowed by DEC-339), so a column scrolled out of the viewport cannot
  be dropped on. Candidates: the camera scrolls while the pointer rests in a band
  at the viewport's end; or the wheel or a key scrolls it mid-drag.
- **Prepend and append.** umbriel's rule: with the strip overflowing, 32 px bands
  at the viewport's ends prepend or append a column
  (`~/.local/src/umbriel/src/workspace/drop_target.cpp:26, 229-240`; RFC-007's
  `rfc-007-prior-art.md`).
- **Zone shape in tall columns**, if the prototype shows nearest-edge triangles
  are wrong there: umbriel's 20–80 % band inserts a row, outside it a column.

Trigger: RFC-007's drag model built. Belongs with RFC-006's programme.
