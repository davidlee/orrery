# IMP-201: Ship toggle-share and strip with the default keymap

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

RFC-008 step 6, group B. Agreed with the user 2026-12-20.

- **`toggle-share`**, `Super+t`: the selection's container between `share-h` and
  `share-v`; from any other rule, `share-h`. `cycle-rule` takes the rules to go round.
- **`strip`**, `Super+Shift+s`: the root becomes `run-h`, whatever is selected. The
  config's copy also set `:width 1/3`; the user chose to ship it without a width, so
  columns take the default, 1/2, or what the root's `run-h` entry already holds.
- **Why not `layout-rule-mode`'s `s`** (the user): `apply-rule` acts on the selection, so
  the root has to be selected first, and the selection stays afterwards.

Promoted the same day. Both config commands and their rows are gone, and CHR-030's row
is closed.
