# Notes SL-046: Move and join: one movement rule in every layout, and a column rule for strips

Durable per-slice scratchpad, tracked in git.

## Behaviour table, awaiting the user's acceptance (2026-12-21)

Put to the user as the closing summary of the inquiry (the run's inq-3, still
open). The user asked for a handover instead of answering. **Neither the
table's whole nor the three details below have been accepted.** The parts
that cite a DEC are ruled.

| W is next to, or in | Move | Join |
|---|---|---|
| next to a window | swaps (as shipped) | stacks with it, W second (DEC-406) |
| next to an open container | swaps with all of it (DEC-400) | goes in |
| next to a minimised item or an embed | swaps past | swaps past (DEC-402, DEC-409) |
| at the end of its row or column, or across it | leaves | leaves |
| in tabs, left or right | steps along the bar, leaves at the ends | the same, but goes into a tab holding a container (DEC-407) |
| in tabs, up or down | leaves | leaves |
| in an overlay | leaves on every side (DEC-401) | leaves on every side |
| in a master-stack | as shipped, but swaps past containers | stacks with a window or goes in; a pair with the master takes its place (DEC-407) |

Landing: DEC-403, DEC-404. Size: DEC-405. New stack's rule: the column rule in
a strip (DEC-410, DEC-411), else across the direction of travel; a stack that
would nest in its own rule is merged into it (IMP-162 D4).

Three details proposed by the agent:

1. Two windows stacked by join start at half each, whatever weights they had.
   This keeps join clear of ISS-063.
2. In a master-stack with two side columns, a join at a column's end hops to
   the other column, as a move does.
3. A column rule that is root-only (a strip) falls back to `share-v`.

Three more, from a Codex review of the inquiry (2026-12-21, by postal), checked
headlessly against the current tree helpers. **Also not accepted.**

4. When the master joins an existing container, that container takes the
   master's place, as a pair does (DEC-407). With today's entry edit the first
   stack window becomes the master instead: `(master-stack () m a (share-v () x
   y))`, m enters -> a is the master.
5. In a master-stack, windows not involved in a join keep their columns. Today
   `:left-max 2` with left a b, right c d: making a pair of a and b, or of m and
   a, pulls c to the left column.
6. A window that leaves an embed up or down in a strip makes a column through
   the same `insert-beside`. DEC-411 does not name this case. Agent's
   proposal: it follows the column rule too, so there is one rule and no
   exception. The review prefers to keep `share-v` there.

The table's landing line should also say that `*entry-policy*` can change
"lands at the bottom" (DEC-403, DEC-404: `:last` is the default); tabs from
above or below, and overlays, ignore it.

## Inputs for drafting

- `take-step` (`src/model/direction.lisp`) is the one place a move enters a
  container; a mode input there covers swap, enter and stack. `accordion-step`
  then has no reason to exist.
- Removing a stack window to make a pair can deal another window into a side
  column. `rule-refitted` (`src/model/tree.lisp`) solves this for a gathered
  run; check whether join's pair needs it.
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
fresh-as-of: 2026-12-21 · design (inquiring, rev 28, sufficiency not accepted) · 98c8784

### Produced
- design run: 13 of 14 inquiries settled — DEC-400..412
- minted: IMP-210 — join into an embed; ISS-063 — master-stack weight leak, left from ISS-062
- research round 1 — `research/research.md` (gitignored), ✓ rows verified

### Learned
- none for memory: the findings are in the records and above

### Open
- inq-3 — the behaviour table and six details above, awaiting acceptance
- SL-039 — takes over the column rule's default (DEC-410); that slice does not say so yet
- revisions owed — see above
