# Notes SL-046: Move and join: one movement rule in every layout, and a column rule for strips

Durable per-slice scratchpad, tracked in git.

## Behaviour table, accepted (2026-12-21)

DEC-413 holds the table and its six details, accepted by the user. Details 4 to
6 came from a Codex review of the inquiry (by postal). Its claims were checked
headlessly against the current tree helpers.

## Drafting: where it stands (2026-12-21)

All five sections of `design.md` are drafted and materialised. The
design-target selectors are recorded. `drafting-ready` is not declared yet: it
waits for the user on section 5, and for Codex on F-9 to F-12.

What the user has said so far. None of it is recorded in the run as a section
review, and sections 1 to 3 were revised for RV-272 findings after these replies:

- section 1: "lgtm"
- section 2: "lgtm", with "keep b's size" (DEC-405, amended)
- section 3: "otherwise looks good", said with F-6 and F-7 open
- section 4: "agree, yes", to the whole of it as summarised, with F-8's ruling
  (one item, DEC-408 amended) and the repairs of F-6 and F-9
- section 5: not shown to the user yet

**Codex reviews as we draft**, at the user's request. After each section, send a
postal note to its launch (`postal_list_agents`), and it raises findings on
RV-272. It only sees mail when prompted, and the user says when results are in.
It has reviewed all five sections and concluded its pass. F-9 to F-12, all minor,
are answered and await its verification; the rest are verified or withdrawn.

### Prototypes

Evidence, not proposed code; gitignored, in `.doctrine/state/sl-046/`:

- `join-proto.lisp`: sections 1 to 3, less the `cross-rule` trait, the restart
  form and the drop hint
- `join-runs-proto.lisp`: selections of several windows, today's settling and
  then section 4's
- `settle-proto.lisp` (load after the runs prototype): RV-272 F-8 and F-9;
  `settle-accepted` is the ruled form. Its `kept-run` clears widths, which the
  design does not
- `kept-master-proto.lisp` (after the settle one): F-9's final repair, the kept
  container refitted from its old one
- `invariants-proto.lisp` (likewise): section 5's invariants on random trees

The user's own `~/.config/orrery/join.lisp` is older than the rulings and
differs from them. It stays until the user agrees to switch (section 4).

## Revisions owed at reconcile

DEC-024 (enter step, overlay row, entry policy), DEC-392 (container tab),
DEC-175 (join wraps as move does), DEC-026 (rule of a container made in a
strip), DEC-221 (the `:column-rule` param), DEC-030 (keys); SPEC-002
§ Directional movement, § Insertion and grouping, the `run-h` row; REQ-014 and
REQ-035, which both say a move enters a neighbouring container. SPEC-004's
restart section: the format reached (12, from 11; its text still says 10), the
formats read, and that a param may hold a saved rule. Settle
ISS-036, ISS-060 and IMP-162.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-21 · design (drafting, all 5 sections written)

### Produced
- design run: 14 of 14 inquiries settled — DEC-400..413
- minted: IMP-210 — join into an embed; ISS-063 — master-stack weight leak, left from ISS-062; ISS-064 — a selection with the master changes sides within its master-stack
- RV-272 — Codex's rolling review of the draft: F-1 to F-4 verified, F-5 withdrawn, F-6 to F-8 verified, F-9 to F-12 answered
- DEC-405, DEC-408 — amended by the user while drafting
- research round 1 — `research/research.md` (gitignored), ✓ rows verified

### Learned
- none for memory: the findings are in the records and above

### Open
- the user's word on section 5 — see above
- RV-272 — F-9 to F-12 await verification
- revisions owed — see above
