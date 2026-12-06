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
