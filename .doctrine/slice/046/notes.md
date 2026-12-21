# Notes SL-046: Move and join: one movement rule in every layout, and a column rule for strips

Durable per-slice scratchpad, tracked in git.

## Behaviour table, accepted (2026-12-21)

DEC-413 holds the table and its six details, accepted by the user. Details 4 to
6 came from a Codex review of the inquiry (by postal). Its claims were checked
headlessly against the current tree helpers.

## Reviewing: where it stands (2026-12-21)

The design run is at `reviewing`. All five sections of `design.md` are written
and the design-target selectors recorded.

- **RV-272**, Codex's rolling review of the draft, is done: every finding is
  verified or withdrawn.
- **The user has approved each section in conversation**, but no section review
  or design acceptance is recorded in the run. Sections 1 to 4: "lgtm",
  "lgtm" (with "keep b's size"), "otherwise looks good", "agree, yes". Section
  5: "looks good". Sections 1 to 4 were revised for RV-272 findings after some
  of these replies.
- **RV-275**, the pi review: two threads (tree mechanics; column rule, tests and
  governance), then a run of the shipped unit suite over the prototype. Ten
  findings; F-3 to F-10 answered. F-1 and F-2 wait for the user: how far
  DEC-413 detail 5 reaches when a window leaves the master's container, or the
  master-stack. The design holds the recommended answer.
- **Then**: verify, conclude RV-275, discharge the reviewing runbook, and ask for
  the section reviews and the acceptance. Every section was edited for RV-275.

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
- `shim-proto.lisp` (after the kept-master one): `tree-move` with its stops, the
  newcomer repair, so that the shipped suite runs over the design. Then
  `leave-master-proto.lisp`: RV-275 F-1, `leave-master-cases.lisp` its cases
- `flips.lisp` (after those; SHARD and SHARDS in the environment): the shipped
  unit tests that fail under the design, 45 at b461b2520. Run it on a private
  copy of the source with its own cache when another session is editing `src/`
- `invariants-proto.lisp` (likewise): section 5's invariants on random trees

The user's own `~/.config/orrery/join.lisp` is older than the rulings and
differs from them. It stays until the user agrees to switch (section 4).

## Revisions owed at reconcile

DEC-024 (enter step, overlay row, entry policy), DEC-392 (container tab),
DEC-175 (join wraps as move does), DEC-026 (rule of a container made in a
strip), DEC-221 (the `:column-rule` param), DEC-030 (keys); SPEC-002
§ Directional movement, § Insertion and grouping, the text on rule handlers
(no-axis step, master-stack entry and swap, the accordion's step), the `run-h`
row; REQ-014 and
REQ-035, which both say a move enters a neighbouring container. SPEC-004's
restart section: the format reached (12, from 11; its text still says 10), the
formats read, and that a param may hold a saved rule. SPEC-005: the exports, and
what `*entry-policy*` and `*column-rule*` govern. Settle
ISS-036, ISS-060 and IMP-162.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-21 · design (reviewing, before the pi review)

### Produced
- design run: 14 of 14 inquiries settled — DEC-400..413
- minted: IMP-210 — join into an embed; ISS-063 — master-stack weight leak, left from ISS-062; ISS-064 — a selection with the master changes sides within its master-stack
- RV-272 — Codex's rolling review of the draft: F-1 to F-4 verified, F-5 withdrawn, F-6 to F-12 verified; done
- DEC-405, DEC-408 — amended by the user while drafting
- research round 1 — `research/research.md` (gitignored), ✓ rows verified

### Learned
- none for memory: the findings are in the records and above

### Open
- the pi review of the whole design, on RV-275 — see above
- revisions owed — see above
