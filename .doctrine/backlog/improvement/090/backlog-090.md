# IMP-090: Focus commands called through the control socket while a switch is pending

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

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
