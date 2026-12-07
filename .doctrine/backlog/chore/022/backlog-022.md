# CHR-022: Test fixtures: share the two-window headless setup and a windows-by-name helper (STD-003)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the SL-016 PHASE-05 Opus review (F8, deferred: the fix edits
existing tests outside the phase).

- `tile-two-windows` (t/headless.lisp, added in PHASE-05) repeats the
  two-window setup of an existing test in t/zoom-headless.lisp (the
  fullscreen toggle test) and of one in t/arrangement.lisp. Move those onto
  the shared helper.
- `toggle-floating-wm` (t/commands.lisp) maps window names to windows with an
  `ecase`, as `wm-focused-on-a-float` (t/context.lisp) does. One shared
  "windows by name" fixture in t/fixtures/ would serve both.
