# Notes SL-046: Move and join: one movement rule in every layout, and a column rule for strips

Durable per-slice scratchpad, tracked in git.

## Behaviour table, accepted (2026-12-21)

DEC-413 holds the table and its six details, accepted by the user. Details 4 to
6 came from a Codex review of the inquiry (by postal). Its claims were checked
headlessly against the current tree helpers.

## Inputs for drafting

- `take-step` (`src/model/direction.lisp`) is the one place a move enters a
  container; a mode input there covers swap, enter and stack. `accordion-step`
  then has no reason to exist.
- Removing a stack window to make a pair can deal another window into a side
  column. `rule-refitted` (`src/model/tree.lisp`) solves this for a gathered
  run. Join's pair needs it too, and so does leaving a side column's container
  (DEC-413 detail 5); `tree-move`'s climb does not refit today.
- Group weight of a pair: in a row or column today's sum keeps the other
  windows' space; for a pair in the master's place the master's own weight
  avoids ISS-063's growth. Not decided.
- The prototype differs from the rulings in: landing (after the recent window),
  stack order (`side-ordered`), master-stack (join did a move), minimised
  neighbours, runs, refusals and embeds. Use it as evidence only.
- Super+Ctrl+arrows: DEC-030's table is stale; the keymap does not bind them.

## Revisions owed at reconcile

DEC-024 (enter step, overlay row, entry policy), DEC-392 (container tab),
DEC-175 (join wraps as move does), DEC-026 (rule of a container made in a
strip), DEC-221 (the `:column-rule` param), DEC-030 (keys); SPEC-002
§ Directional movement, § Insertion and grouping, the `run-h` row; REQ-014 and
REQ-035, which both say a move enters a neighbouring container. Settle
ISS-036, ISS-060 and IMP-162.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-21 · design (inquiry settled and accepted) · 17d1af6

### Produced
- design run: 14 of 14 inquiries settled — DEC-400..413
- minted: IMP-210 — join into an embed; ISS-063 — master-stack weight leak, left from ISS-062
- research round 1 — `research/research.md` (gitignored), ✓ rows verified

### Learned
- none for memory: the findings are in the records and above

### Open
- SL-039 — takes over the column rule's default (DEC-410); that slice does not say so yet
- revisions owed — see above
