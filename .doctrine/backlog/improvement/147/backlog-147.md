# IMP-147: Picker shows a preview image of each window

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split out of IMP-139 on 2026-12-13. The user's original idea there: "the actual
picker needs to be pimped the fuck out. Chiefly, it'd be great to have a
preview of the window as last / currently drawn".

**Where it would go.** In the window kind of IMP-139's picker plugin
(`~/.config/orrery/noctalia/picker/pick.luau`), as a preview pane beside the
list or a larger image for the selected row. noctalia's `ui.image` shows local
files only, so each preview needs an image file on disk.

**Needs CHR-035**, the research into capturing one window's image, including
windows that are hidden, held by another context, or orphaned. That decides
whether previews are cheap enough to make on open, or must be kept up to date
as windows draw.

Open questions for when it starts:

- Preview for the selected row only, or a thumbnail per row?
- Window kind only, or tree rows too (IMP-139's `tree` kind)?
- Image lifetime: made on demand, or cached per window and refreshed when it
  draws?
