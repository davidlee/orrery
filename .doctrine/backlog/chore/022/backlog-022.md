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

## Resolution

- `windows-named (names by-name)` in t/fixtures/wm.lisp: the windows NAMES
  designate through the alist WINDOWS-BY-NAME builds, signalling on a name the
  alist does not hold (the `ecase` used to signal, quietly, by focusing NIL).
  Four sites use it, two more than the item found: `layered-wm` and
  `container-move-wm` each carried the same local `named` mapper.
- `tile-two-windows` takes `:focus`, defaulting to a, so the two duplicated
  setups moved onto it: the fullscreen toggle test (t/zoom-headless.lisp) and
  `split-down-puts-the-next-window-below-the-focused-one`
  (t/arrangement.lisp), which passes `:focus 'b`.
- A fixture's name for a window is its proxy: `windows-by-name` is given the
  names the fixture's own options name windows by, so `toggle-floating-wm` and
  `wm-focused-on-a-float` now key their windows by plain symbols (A, B, C, D,
  F) rather than keywords, matching the plain-symbol names their callers pass.
  No test asserts on those proxies.
- Landed by rebase, not merge: the work was done in a `chr022` jj workspace
  off b8069f21, a side line by the time it was ready, so
  `jj rebase -s <code> -d @-` replayed it onto the main line. One conflict, in
  this item's own `.toml`: main had triaged the item and tagged it `next`
  after the workspace was cut, so the status lines clashed. The workspace was
  retired with `jj workspace forget`, which drops the git worktree entry; its
  directory was removed.
- Gate, re-run on the main line after the replay: integration 1094 checks
  green, lint 0 warnings, unit 12525 of 12526 — the failure
  (`FACADE-EXPORTS-PUBLIC-API`: `RULE-TRAITS-STYLE-PARAMS` uncurated) belongs
  to `6864e516`, which exports the name without adding it to t/layers.lisp's
  list, and predates this item.
