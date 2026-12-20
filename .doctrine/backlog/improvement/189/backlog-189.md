# IMP-189: Retire the per-tier and per-direction commands that bindings with arguments replace

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

A key can now bind a command with its arguments (IMP-019), so commands that
only fix an argument are no longer needed.

- **Done 2026-12-20:** `toggle-show-floats`, `toggle-show-pinned` and
  `toggle-show-pad-tier` are removed; a key binds `(toggle-show-tier :floats)`
  and so on (DEC-320). The user's config was converted first.
- **To decide:** the per-direction families, `focus-left`, `grow-left` and the
  like, over `focus`, `move-edge` and others. The control socket and pickers list
  them as commands, and the functions under them are not all `defcommand`s.
  IMP-130 and RFC-008 step 4 bear on this.
