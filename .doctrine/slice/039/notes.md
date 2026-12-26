# Notes SL-039: Rule defaults and the default context rule

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design triage (2026-12-18, exploring)

Evidence (read-site survey of `src/`):

- Literal fallbacks for tabled keys: `master-ratio` (`:ratio 1/2`),
  `run-width`/`run-margin`/`run-duration`/`run-easing`
  (`src/model/builtin-rules.lisp`), and `(getf params :left-max 0)` at
  `builtin-rules.lisp` (3 sites) and `direction.lisp:186`.
- Raw `rule-params` callers: `plan.lisp` (reserve, rule-call-params, bar
  params), `resize.lisp`, `direction.lisp`, `animation.lisp`, `wm.lisp:865`
  (motion-param validation), `queries.lisp:123` (layout query output),
  `tree.lisp:995` (`tree-set-param` write base).
- Style-derived composition already exists: `rule-call-params` =
  `(params-over stored (style-params style))`, `plan.lisp:498`.
- `*rules*` first entry: `make-cell` (`wm/cell.lisp:81`), `resolve-rule`
  `(nil nil)` (`wm/restore.lisp:45`). `cycle-rule` also reads `*rules*`, as
  the cycle — unchanged.
- Rule traits are stored on the rule symbol's plist (`rule.lisp:126`).

Open questions: design run `inq-1`..`inq-5` (`doctrine design tree SL-039`).

Risks: a decision site left on raw params (the slice's main risk); query output
(`queries.lisp:123`) — should it report stored or effective params?

Inference, unverified: accordion's `:open-min` reads two different literal
fallbacks (0 at `builtin-rules.lisp:384`, 1 at :394/:428). Out of scope
(style-derived), noted for a backlog item.

## Design resumed (2026-12-26)

The survey above is out of date; `research/research.md` (local, git-ignored)
replaces it. What changed or was missed:

- REQ-034, criterion 4: a rule reads no special variable for policy. So a rule
  cannot consult the defaults itself; the evaluator hands it complete params.
- The accordion has defaults of its own since SL-047: `:duration` 220 and
  `:easing` `:expo-in-out` (`fold-after`). The scope does not list them (inq-6).
- `*column-rule*` exists, is exported, and is to give way to the table (DEC-410;
  inq-7).
- DEC-221 and DEC-330 chose root params without a shipped special, to keep one
  home and to spare perturbation rows. This slice reverses that part. The rows
  no longer lengthen the run: one child makes every perturbation (ISS-027).
- Several master-stack functions read a default and write the stored entry in
  one function (`direction.lisp`, `resize.lisp`): they need both values.

## Points for the draft (advisory review by orrery.113, 2026-12-26)

Received over postal; each was weighed against the code as read, none is a ruling.

- Perturbation rows build on OLD without modifying it, and give run-h and the
  accordion motion values unlike each other's and both shipped pairs. The runner
  checks only that the whole variable changed, so check that all nine defaults
  did.
- The perturbation run finds tests that read a default, not a decision path left
  with a hardcoded one. Test each path with the key unset under an unusual
  default.
- A stored value equal to the default is still an override: it survives a change
  of the default and a save and restore; clearing it then follows the new default.
- `(setf (rule-default ...))` keeps the rule's other defaults and builds a new
  value: it never modifies a shared or literal list.
- DEC-507: choose the fallback a container really gets before the restore note is
  written, since the note names it (`rule-from-saved` formats the default today).

## A further review pass (written after RV-313, 2026-12-26)

None is needed before the lock: the one pass covered all six sections, found no
blocker, and its repairs are small. They were not verified by the reviewer. What
a later look should probe, at the plan or in the audit: that the pairs check in
`replaced-parent` rejects both old answer forms, and that section 5's table of
decisions is still complete against the code as built.

## Planning (2026-12-26)

- Tests that pin a shipped default, measured by changing the literals to the
  perturbation values in a scratch copy, unit suite only: 72 for the params (17
  in built-in-rules, 13 in edge-moves, 10 in direction-answers, 7 in
  directional-move, the rest in 11 other suites) and 4 for the default rule (3 in
  contexts, 1 in embeds). Integration was not measured.
- Design section 5's table of decisions omits `master-stack-run-edge`, which reads
  `:left-max` for the edge of a selected run that spans columns. PHASE-01/EX-9
  adds it. `master-stack-run-rule` also reads it, but asks only for the master,
  which does not depend on it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-26 · plan drafted, five phases, awaiting the user's review · on main

### Produced

- Design, locked at run revision 48: `design.md`
- DEC-501 to DEC-507
- RV-313, the review pass
- `plan.toml`, `plan.md`, `commitment-ledger.toml`; RV-315, the plan's commitments
  review, answered

### Learned

- The design supersedes the triage notes and `research/research.md` above where
  they differ.

### Open

- RV-313 F-1 is carried by PHASE-01/EX-5 and PHASE-01/VT-4; the raiser has not
  verified the transcription.
- RV-314, the plan's sequencing review, has no findings yet: orrery.113 was asked
  and wants the user's direct word first.
- RV-313 F-2 to F-5 are answered; the reviewer has not verified the repairs.
- At reconcile: the specs and decisions listed in the design's last section.
