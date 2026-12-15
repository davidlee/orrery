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

## Note, 2026-12-11 (scoped)

`SL-029` delivers the pinned tier: a context outside the sequence, shown through
its floats only, with `pin`/`unpin` as config commands over existing primitives.
`DEC-252` settles the storage (outside `WM-CONTEXTS`, no flag on the window or
the context at runtime), `DEC-253` the focus rule, `DEC-255` what unpinning into
a context that already holds the window does.

A dashboard or clock that should appear in a context created later is the same
tier: the pin is a context outside the sequence, so nothing needs to be
re-attached to each new one.

## Note, 2026-12-13: one idea, confirmed

The user, asked whether a *pinned context* and a *sticky window* were the same
thing: "they're the same thing". The idea is delivered by `SL-029` (the pinned
tier), and the `pin` / `unpin` commands its config surface needs are shipped
config, not `src/`: `config/commands.lisp:252-282`, bound from
`~/.config/orrery/init.lisp:370-371` (PRD-003, DEC-223). Corrected 2026-12-14 —
an earlier version of this note said they were nowhere but the user's config.

Consequence for chrome: IMP-150 wants a third ring role for a window shown from
this tier. Since the mechanism is a context, the role belongs to the tier, not
to a flag on the window — the same reading that lets SL-030's pad slot join the
vocabulary later.

## Resolved, 2026-12-15 (delivered by SL-029)

SL-029 built the pinned context (IMP-114's first half): a window pinned there
is shown in every context, over the current one, through its floats (DEC-252,
DEC-267; SPEC-003). `pin` and `unpin` are still the user's config commands;
promoting them is IMP-155.
