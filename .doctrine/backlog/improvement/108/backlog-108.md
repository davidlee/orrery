# IMP-108: Context setups: per-context default rule and keymap, by name or template (REQ-043) — light slice

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Out of date in the text below:** "Today a context carries only a name and a new-window policy (DEC-097)" is stale: it also carries style changes, extension attributes (SL-048), role, visited and floats-shown flags.


REQ-043. A context, by name or as a template for new contexts, carries its
own default rule and keymap; its bindings apply while it is current and fall
through to the global keymap. Today a context carries only a name and a
new-window policy (DEC-097). Touches keymap dispatch, context state and
restart state: a light slice.

## Note (2026-12-28)

SL-039 added the global `*default-rule*`, which a new context's root takes. The rule half of this
item is now a value per context that wins over it.
