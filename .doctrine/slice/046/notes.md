# Notes SL-046: Move and join: one movement rule in every layout, and a column rule for strips

Durable per-slice scratchpad, tracked in git.

## Behaviour table, accepted (2026-12-21)

DEC-413 holds the table and its six details, accepted by the user. Details 4 to
6 came from a Codex review of the inquiry (by postal). Its claims were checked
headlessly against the current tree helpers.

## Drafting: where it stands (2026-12-21)

Sections 1 to 4 of `design.md` are drafted and materialised. **Section 5,
verification and code impact, is not written.** It is the last one.

What the user has said so far. None of it is recorded in the run as a section
review, and sections 1 to 3 were revised for RV-272 findings after these replies:

- section 1: "lgtm"
- section 2: "lgtm", with "keep b's size" (DEC-405, amended)
- section 3: "otherwise looks good", said with F-6 and F-7 open
- section 4: only the ruling on several windows, "as column, yes" (DEC-408,
  amended). The user was also asked if the rest was right and has not said.

**Codex reviews as we draft**, at the user's request. After each section, send a
postal note to its launch (`postal_list_agents`; it was `orrery.62`), and it
raises findings on RV-272. It only sees mail when prompted, and the user says
when results are in. F-6 and F-7 are answered and await its verification;
section 4 has not been reviewed yet.

### Owed to section 5

Regression cases promised on RV-272:

- F-3: an embed in a master-stack's left column keeps its side when a window
  joins there. Assert the columns shown, not the leaf order.
- F-4: joining a master-stack that shows one side column leaves minimised
  windows on that side.
- F-6: save and restore a strip whose `:column-rule` differs from
  `*column-rule*`, then make a column. Also a saved rule that no longer exists.
- F-7: a drop on the band of an existing column; a paste or sent items on a
  pending split.

Other cases:

- A selection of several windows joining inside a master-stack keeps the
  others' columns. **Use trees with container ids**: `release-run` restores
  params by id, so a tree without ids (as `tree-of` builds) passes wrongly.
- The rows of DEC-413's table, as pure tables. Rows that flip are listed in
  `research/raw/code.md`, "Tests that would flip".

Code impact to include:

- `scripts/perturb-defaults.lisp`: `*entry-policy*` perturbs to `:last`, which
  becomes the default, so it needs another value; `*column-rule*` needs a row
  (STD-001).
- `docs/keys.md` (the move rows and the paragraph on `*entry-policy*`),
  `docs/layout.md` (strips and their params).
- Selectors for the runbook step `draft.selectors`, from that section.

### Prototypes

Evidence, not proposed code; gitignored, in `.doctrine/state/sl-046/`:

- `join-proto.lisp`: sections 1 to 3, less the `cross-rule` trait, the restart
  form and the drop hint
- `join-runs-proto.lisp`: selections of several windows, today's settling and
  then section 4's

The user's own `~/.config/orrery/join.lisp` is older than the rulings and
differs from them. It stays until the user agrees to switch (section 4).

## Revisions owed at reconcile

DEC-024 (enter step, overlay row, entry policy), DEC-392 (container tab),
DEC-175 (join wraps as move does), DEC-026 (rule of a container made in a
strip), DEC-221 (the `:column-rule` param), DEC-030 (keys); SPEC-002
§ Directional movement, § Insertion and grouping, the `run-h` row; REQ-014 and
REQ-035, which both say a move enters a neighbouring container. Settle
ISS-036, ISS-060 and IMP-162.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-21 · design (drafting, sections 1-4 of 5) · 8005e78

### Produced
- design run: 14 of 14 inquiries settled — DEC-400..413
- minted: IMP-210 — join into an embed; ISS-063 — master-stack weight leak, left from ISS-062
- RV-272 — Codex's rolling review of the draft: F-1 to F-4 verified, F-5 withdrawn, F-6 and F-7 answered
- DEC-405, DEC-408 — amended by the user while drafting
- research round 1 — `research/research.md` (gitignored), ✓ rows verified

### Learned
- none for memory: the findings are in the records and above

### Open
- design section 5, and the user's word on the rest of section 4 — see above
- RV-272 — F-6, F-7 await verification; section 4 awaits review
- revisions owed — see above
