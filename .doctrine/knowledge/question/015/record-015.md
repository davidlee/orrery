# QUE-015: What do we call the display stack order, when layer already means two other things?

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

`layer` carries three senses here, and the third is new.

| sense | where it is owned |
|---|---|
| source architecture: L0 to L5, one package each | PRD-002's glossary, ADR-003 |
| tiled or floating membership of a cell | `plan-layer`, `window-layer`, DEC-180 |
| a level of the display stack: tiles, floats, pad, pinned | RFC-003's Outcome, IMP-114 |

The third sense is the one RFC-003's Outcome and IMP-114 use most, and the one
with no owner. PRD-002's glossary owns the first; it cannot also own the third
without making "the WM layer" ambiguous in the same paragraph.

Candidates for the third sense: **tier**, plane, stratum, deck. Taken already:
`band` (SL-024's accordion bands), `stack` (the operation, "raise"), `overlay`
(a property of a context, not a level).

Where the chosen word would appear: `plan-layer`'s docstring, IMP-114's
display section, IMP-093's REV (a cell becomes a forest), IDE-024's leaf prose,
and any chrome that ever names a level.

A preference, not a ruling: `tier`. One syllable, unused in `src/`; its only
prior use is `docs/GLIVER-VS-ARGEN.md` §5's table of drag contracts, which is
unrelated and could be read as "kind of drag".

## Note, 2026-12-11

Deferred. The work does not wait on it, so the two slices use **tier** as a
working word (`DEC-252`, `SL-029`, `SL-030`) without settling it here. `layer`
keeps its two existing meanings in the meantime.

What still needs an answer before any user-facing surface uses the word: the
display stack has a name, and `PRD-002`'s L0–L5 already own `layer`.
