# IDE-018: Display power off that any input wakes

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-06 from the user's umbriel binds (`Mod+Ctrl+P`, `dpms-off`;
"any input wakes them"). IMP-070 binds `wlopm --toggle '*'`, so the same key
wakes the outputs, but no other input does.

orrery sees only bound keys and pointer interactions, not all input, so
wake-on-input probably belongs to river or an idle daemon (e.g. swayidle's
`resume` hook). Check what river 0.5 offers before building anything.
