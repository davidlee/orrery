# IMP-200: restore-last reaches the windows minimised in the pins or a shown pad

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`restore-last` reads the current context's cell only (`restorable-windows`,
`src/commands/minimise.lisp`). A window minimised in the pins or a pad is out of its
reach: only its bar, or `focus-window`, opens it. `minimise-tier` (IMP-199) makes this
easier to meet, since one key can minimise every pin.

Was open: whether `restore-last` acts on the layer the keyboard is in, or on every shown one.
After `(minimise-tier :all)` on the pins the keyboard is back in the base, so the first
alone does not reach them.

**Decided** (the user, 2026-12-20): every shown layer, the window used last first.

- Hidden pins and a hidden pad are passed over and stay hidden. The current context's
  hidden floats still count and are shown.
- The never used come last: the context's, then the pins', then the pad's.
- `detach-minimised` still acts on the current context alone.
- Accepted cost: a pin minimised on purpose can come up in any context.

**Built 2026-12-20** in `src/commands/minimise.lisp`: `restorable-windows` takes a cell,
and `restorable-occurrences` gathers those of the shown cells, ordered by the seat's whole
history. `recent-first` compares with `equal`, so it orders occurrences too. DEC-345,
SPEC-003, SPEC-005 and `docs/keys.md` follow. Unit, integration, lint, Luau and the
perturbation run pass.

A window minimised both here and in a layer above takes two presses, and the one that
opens the covered copy shows nothing, as before.
