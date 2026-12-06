# CHR-018: DEC-011's keymap is stale

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in the navigation survey (2026-12-06). DEC-011 (accepted) records the
default root keymap, twice amended into this state:

- `Super+Next` / `Super+Prior` → `focus-next` / `focus-previous` (tree order)
- `Super+Shift+Next` / `Super+Shift+Prior` → `swap-next` / `swap-previous`

SL-010 gave `Super+Prior` / `Super+Next` to `previous-context` / `next-context`
and `Super+Shift+Prior` / `Super+Shift+Next` to the context-move pair, and
`Super+n` / `Super+p` / `Super+Shift+n` / `Super+Shift+p` to tree-order focus
and swap. The change is recorded in SL-010's `design.md`, `plan.toml` (EX-3),
`notes.md` (post-run, user-directed) and `handover.md`, but never as a decision
amendment — and DEC-011's body still reads the SL-004 way.

So an accepted decision contradicts the shipped keymap
(`src/commands/commands.lisp`, `*root-keymap*`). Under the authority model that
is drift, not a preference: either DEC-011 is amended, or the code is wrong.

Fix: amend DEC-011 with the SL-010 rebindings and its current binding count
(read from the code when it lands), then check the README's default keys
against it. Do not edit DEC-011's older amendments — the decision body is
append-only in practice, as SL-004 did.

Related: DEC-011, DEC-030, DEC-103, SL-010, CHR-011 (the same class of stale
citation).
