# IDE-037: Right click on a bar: toggle minimise, with a preview

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the user, 2026-12-20, during SL-040's live check. Two thoughts about clicks on bars:

- **Right click** "doesn't do much on a minimised bar. Should it toggle eg minimised
  state (with preview)?" By the source, a right press on a bar is an ordinary click
  today, the same as left (river reports any button; only a left press can hold).
  What "preview" means is open: show the window while the button is held, or show an
  image of it (CHR-035).
- **Double-clicking a tab** doesn't minimise it. By DEC-344 only a window's own title
  does; its record gives no reason for leaving tabs out. Supporting it means a tab
  press counts for a double-click (`press-title-p`, src/model/gesture.lisp), and
  amending DEC-344.

Right click as minimise/open on every bar, tabs included, would cover both.
