# IDE-017: Sticky windows: a window shown in every context, such as a pinned floating clock

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-06 from the user's umbriel binds (`Mod+P`, window-toggle-pinned;
the clock window on Ctrl+Alt+Shift+L). A sticky window follows the user to
every context. Today a window can be attached to many contexts by hand
(ADR-005), but a new context would not hold it. Most useful with floating
(IMP-053).

## Note, 2026-12-08 (RFC-003 Outcome)

Pencilled in: one pinned layer per display, itself a context outside the
sequence, always shown above the pad slot. Pinning is a move into it, not a
flag on the window. Mechanism: IMP-114. This bears on PRD-001's OQ-10 (one
mechanism or two): one mechanism, two slots.
