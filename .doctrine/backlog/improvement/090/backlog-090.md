# IMP-090: Focus commands called through the control socket while a switch is pending

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** click-focus (src/wm/seat.lisp:369-373) and focus-sibling (src/commands/commands.lisp:504-508) now discard via the shared `end-gesture`/`user-focus` path [read] (seat.lisp:347-367, mode.lisp:40-46). `focus-in-layer-order` (commands.lisp:182-193), `focus-last` (:328-336) and `focus-other-layer` (:387-396) still call `take-focus`, which leaves a same-cell pending switch alone [read] (seat.lisp:347-359). Item still `triaged`; no DEC settles the family [read].
- **Left:** Decide whether focus-next/previous/last/other-layer discard a pending switch in-cell, and whether a named discard helper is wanted.
- **Out of date in the text below:** Stale: the quoted `(when (seat-switch seat) (leave-mode seat))` pair is no longer in click-focus/focus-sibling; both now use `end-gesture`. focus-other-layer's docstring states it leaves an in-cell switch alone.


The control socket calls any nullary command without a keymap (RV-060 F-12),
so a command can run while a Super+Tab switch is pending (DEC-058). SL-014's
`focus-sibling` discards the pending switch first, uncommitted, as
`click-focus` does (DEC-132). The other focus commands (`focus-next`,
`focus-previous`, `focus-last`, directional `focus-*`) do not. Decide whether
they should, and whether a shared `discard-switch` helper should replace the
`(when (seat-switch seat) (leave-mode seat))` pair now in `click-focus` and
`focus-sibling`. Source: SL-014 design § Sibling focus, C-197.

SL-016 (2026-12-07) adds `focus-other-layer` to this family: it sets the focus
with `take-focus` and leaves a pending switch alone, as the commands above do
(SL-016 design § Focus and commands). Decide it with them.

## Note, 2026-12-07 (SL-016 reconcile, RV-075)

`focus-other-layer` (SL-016) joins the focus commands this item lists: it
reads the seat's focus history like `focus-last`, so it meets the same
pending-switch question when called through the control socket.
