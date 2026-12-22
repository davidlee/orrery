# IMP-189: Retire the per-tier and per-direction commands that bindings with arguments replace

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** Per-tier toggles removed and `toggle-show-tier` takes a tier (`src/commands/tiers.lisp:24`; keymaps `:183-185`), commit 6c7bd14 [read]. Per-direction families still exist and are published commands via `define-side-commands focus/grow` (`src/commands/commands.lisp:200-232`, `:926-972`) [read]; `focus-left`/`grow-left` remain in keymaps/tests [read]. RFC-008 records per-direction families undecided [read].
- **Left:** Decide and, if accepted, retire `focus-*`, `grow-*` etc. in favour of argument-taking commands, updating command table, socket and pickers.


A key can now bind a command with its arguments (IMP-019), so commands that
only fix an argument are no longer needed.

- **Done 2026-12-20:** `toggle-show-floats`, `toggle-show-pinned` and
  `toggle-show-pad-tier` are removed; a key binds `(toggle-show-tier :floats)`
  and so on (DEC-320). The user's config was converted first.
- **To decide:** the per-direction families, `focus-left`, `grow-left` and the
  like, over `focus`, `move-edge` and others. The control socket and pickers list
  them as commands, and the functions under them are not all `defcommand`s.
  IMP-130 and RFC-008 step 4 bear on this.
