# ISS-014: Window picker shows only ids: noctalia dmenu hides the text after the tab

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found at SL-011 PHASE-08 VH-1 (2026-12-06). `orrery windows | noctalia dmenu |
orrery attach-window -` works, but the picker lists only the window ids.

Evidence: the CLI's line output carries all three fields, tab-separated
(`@cwpcccd<TAB>com.mitchellh.ghostty<TAB>orrery.12 | ~/dev/orrery | …`), per
the `windows` query's `(:line id app-id title)`.

Inference (unconfirmed): noctalia's dmenu shows only the text before the first
tab, or renders tabs as nothing. Probe: `printf 'first\tsecond third\n' |
noctalia dmenu`.

Constraint: the designator is the text before the tab (SL-011 PHASE-01
negative control D), so replacing tabs with spaces breaks `attach-window -`.

Options: a noctalia display option, if one exists; a pipeline transform that
shows `title — app-id` and recovers the id after the choice; or a line format
whose designator survives the picker. The contexts picker has the same shape;
contexts with no name show only `@id<TAB>position`.

## Triage (2026-12-07)

Evidence (noctalia 5.6.0 source, `src/launcher/dmenu_stdin_provider.cpp`):
each stdin line splits at its first tab into `title` (before) and `subtitle`
(after); the selection printed is the raw line. `launcher_panel.cpp:404`
shows the subtitle only when `shell.launcher.compact` is false, and
`~/.local/state/noctalia/settings.toml` sets `compact = true`. So the id is
the title and app-id + title are a hidden subtitle. Not a noctalia bug; the
inference above was half right (text after the tab is hidden, by config).

Constraint, restated: DEC-112 (accepted) reads only the first tab field as the
designator; DEC-171 (proposed, SL-015) keeps the picker line unchanged.

Options:
- A. Set `compact = false` (desktop config, no orrery change). Row shows the
  id large, `app-id title` small beneath. Search matches both.
- B. Swap the line order so the readable text is first and the designator
  last (`title · app-id<TAB>@id`); designator = text after the last tab.
  Tab-free typed text designates as now. Supersedes DEC-112; touches both
  queries, both parsers, README, tests; conflicts with DEC-171's "unchanged".

## Resolution (2026-12-07)

Option A tried first (noctalia `compact = false`): works, but the id is the
large text. Option B taken, as DEC-178 (supersedes DEC-112): picker lines end
with the designator; the context and window parsers read the last tab field.
No flag: the parser cannot tell which order produced a line. Tests: parser
cases flipped, line-order tests updated, and
`every-picker-line-designates-its-own-item` pins line format and parser
together. Unit 5744/5744, integration 874/874, lint 0 warnings. noctalia keeps
`compact = false`, so the id shows small beneath the title.
