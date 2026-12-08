# IMP-108: Context setups: per-context default rule and keymap, by name or template (REQ-043) — light slice

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

REQ-043. A context, by name or as a template for new contexts, carries its
own default rule and keymap; its bindings apply while it is current and fall
through to the global keymap. Today a context carries only a name and a
new-window policy (DEC-097). Touches keymap dispatch, context state and
restart state: a light slice.
