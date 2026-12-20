# CHR-049: context.lisp holds five subjects: give embed resolution and the pads their own files

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

RV-267 F-7. Found by the review of CHR-047.

## Sketch (agreed 2026-12-21)

Five files, one per subject, each using only those before it. Two files would not
load cleanly: pads need the tier readers, which need embed resolution, and moving a
window needs the pads' macro `with-departures`, so the rest of `context.lisp` would
have to load both before and after them.

- `context`: the struct, lookups, checks, layers, and the sequence's operations.
- `embeds`: what an embed resolves to.
- `tiers`: what a cell shows and owns; the display's cells, layers and tiers.
- `pads`: pads, departures, showing and hiding a tier.
- `membership`: minimise and restore; join, leave, move, float; `remove-context`.

Definitions move verbatim: no change to behaviour, names or exports.
`t/context.lisp` is left whole.

## Outcome (2026-12-21)

Built as sketched. A line count of the old file against the five shows only comment
headings changed, and no definition names one from a later file among the five.
SPEC-003, SPEC-004, `docs/architecture.md` and two memories name the new files.

Unit, Luau and integration suites and the perturbation run pass. Lint gives 0
warnings, warm and from a cache with no orrery fasls; that cold run did not show
ISS-040's `context-cell` warning. The unit suite took 10.1 s against its 5 s budget,
as before (CHR-048).
