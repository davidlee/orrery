# Review RV-118 — reconciliation of SL-025

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Audit of SL-025 (five phases, all `completed`) against its locked design
(revision 63), its `commitment-ledger.toml`, ADR-005, SPEC-001/REQ-027 and
POL-001/POL-002. Mode: conformance, self-audit (the seat drives both roles).

### What the slice claims

`current-cell` answered two questions. It is replaced by `presented-cell` (the
cell the pass is for) and `showing-cell` (the cell that shows a given window),
and the nine sites that resolve a cell for a *subject* now ask the second. The
one intended behaviour change: a command that resolves a cell for its subject and
finds none does nothing, where it previously acted on the presented cell.

### Lines of attack

1. **The one behaviour change is real and only where claimed.** `edit-float-box`
   reached through another context's window writes nothing; every other site is
   behaviour-neutral. The neutrality claim rests on *unreachability* (no focus
   occurrence survives in a cell that stopped holding its window), not on counts
   — re-read the mechanism, not the numbers.
2. **The renames are the design's, site by site.** Nine sites, two helpers
   (`showing-cell`, `presented-cell`), the census empty across `src/`, `t/`,
   `README.md`, SPEC-001, REQ-027 and the shipped config.
3. **Tests test behaviour.** `STD-002`: the guard's test must fail without the
   guard. The phase deleted it and reproduced the red; check that the assertions
   that carried it are the ones that can fail (the wrong-cell write leaves tree,
   floats, focus and hint `eq`).
4. **The commitments.** Every `C-NN` in `commitment-ledger.toml` names where it
   is satisfied; check each against the tree, not against the ledger's `how`.
5. **The gates.** `just gate` (12553 checks, 0 fail), `just perturb` (unit 12553 +
   integration 1094, both clean), `just integration`, `doctrine spec validate
   SPEC-001`, `doctrine check gate`. POL-001 and POL-002 must be satisfied with no
   waiver: `ISS-033` and `ISS-034` were fixed on the user's decision (a) rather
   than waived.
6. **Conformance leads.** `doctrine slice conformance 25` after recording
   PHASE-05's delta: 9 undeclared (8 `.doctrine/**` records — expected; and
   `scripts/perturb-defaults.lisp`, the ISS-034 fix) and 0 undelivered. Each needs
   a disposition, not a shrug.
7. **Prose that the code now falsifies.** Two amendments are known and pending:
   `design.md:169-171` (`swap-last`'s "two different questions") and the
   `showing-cell` thread note (`design.md:141-151` vs `:175-176`). Look for others
   of the same kind — a design sentence the landed code disproves — and for the
   plan's `EN-2` naming `doctrine spec edit`, a verb that cannot edit prose.
8. **What is deliberately not closed here.** `CHR-032` (site classification once
   a second context is shown) and `IMP-134` (the perturbation driver is untested)
   are owned follow-ups; confirm they exist and say what they do not cover.

### Evidence as run, by the seat

- `just gate` → exit 0; `just lint` 0 warnings; `just test` 12553/12553.
- `just perturb` → pass; child log `Did 12553` (unit) then `Running test suite
  INTEGRATION` / `Did 1094`.
- `doctrine check gate` → exit 0.
- `doctrine spec validate SPEC-001` → clean.
- Census `grep -rni current-cell src t README.md .doctrine/spec/tech/001/spec-001.md
  .doctrine/requirement/027 ~/.config/orrery/init.lisp` → empty.

Reviewers read and reason; the seat runs the suites (two children in one worktree
race ASDF).

## Synthesis

The code is aligned. Three independent read-only reviewers traced the site table
against `src/`, the one intended behaviour change against its callers, and the
neutrality claim against every writer of a focus occurrence; none could build a
path that leaves an occurrence in a cell that no longer holds its window, and the
new test fails without its guard. Fifteen findings, no blocker: three major, all
about *documents*, not code.

What the audit changes about SL-025's story: the slice's substance (two names, one
behaviour change, one guard site, a green gate) is right, and the paperwork around
it is not. Two design sentences state things the code disproves; three governed
documents name a CLI verb that cannot do the job it is credited with; the design's
file table omits two of the paths the slice changed, which is why a legitimate
`scripts/` fix reads as undeclared; and the commitment ledger reports rows clean
against the slice's own records. The rename also leaked past the census into
`IMP-114`'s body and an active memory — the census was correctly scoped and simply
never looked at `.doctrine/backlog` or `.doctrine/memory`.

## Reconciliation Brief

### Per-slice (direct edit) — needs no user act

- **`design.md` file table (§6)** [F-6]: append `.doctrine/requirement/027/requirement-027.toml`
  (the third occurrence) and `scripts/perturb-defaults.lisp`; correct the census
  paragraph's completeness claim.
- **`notes.md` harvest** [F-15]: add `CHR-033` beside `CHR-032` and `IMP-134`, so
  PHASE-05/EX-5's list is literally met.
- **`commitment-ledger.toml`** [F-7, F-13]: write the variance into `C-07`, `C-17`,
  `C-18`, `C-22`, `C-24` and `C-25`'s `note` fields. No quote changes; this is the
  ledger admitting what the slice's own records already say.
- **`README.md`** [F-4]: give `src/wm/context.lisp` its own row carrying
  `presented-cell` and `showing-cell`, and drop the symbol from the `wm.lisp` row.
- **`t/cell.lisp:268`** [F-12]: trim the comment to the one case the test
  exercises. Comment only; suite re-run.

### Per-slice (direct edit) — needs the user's design act (run locked at rev 63)

- **`design.md:169-171`** [F-1]: `swap-last`'s "two different questions" is false;
  replace with the same-question-asked-twice account, pointing at the site-table
  row at `:257` that already says it correctly.
- **`design.md:156-167` and `src/wm/context.lisp:60-70`** [F-2]: add
  `On the WM thread only.` to the block and to the docstring it transcribes, so
  `:175-177` and PHASE-02/EX-1 become true together. One docstring sentence, no
  behaviour change.
- **`design.md:554`, `:599`** [F-3]: the SPEC-001 rename landed through `REV-026`,
  not `doctrine spec edit`.

### Doctrine records (own verbs, no REV)

- **`IMP-114`** [F-8, F-9]: `(current-cell wm)` → `(presented-cell wm)`; name
  `write-float-box`'s `plan-inputs` read and `split`'s presented hint among the
  pass sites it owns.
- **`mem_01a25df6c5297322887b5672226b51c0`** [F-8]: the `pin` snippet calls the
  retired `(current-cell)`.
- **`CHR-032`** [F-10]: carry both refusal branches, the neutrality re-read
  (`notes.md:91-97`), the untestable positive path, and the float half of the
  invariant that no property test covers.
- **`CHR-033`** [F-11]: `SPEC-001:23-24` and `REQ-027` AC-1 enumerate the guarded
  readers without `showing-cell`; add at the next spec touch.
- **Selector registry** [F-5, load-bearing]: `doctrine slice selector add 25` for
  `scripts/perturb-defaults.lisp` — single file, not `scripts/**`.

### Escalations — not a reconcile surface

- **`plan.toml` PHASE-05/EN-2** [F-3]: names `doctrine spec edit`, which cannot
  edit prose; `EX-2` one row later names the revision that actually landed.
  Criteria ids are immutable-append, so the repair is an appended criterion
  recording the variance — a plan act, for the user.
- **`plan.toml` PHASE-02/EX-1** [F-2]: its thread-note clause is unmet as written;
  the F-2 amendment meets it rather than renumbering anything. If the user prefers
  to drop the requirement instead, that too is a plan act, not a reconcile one.

### No change

- **Design site-table line citations** [F-14]: `design.md:37-46` pre-authorises
  drift; every symbol named is the right one.

## Reconciliation Outcome

Landed now (no design act needed), plus one correction to this brief and four
items held for the user's design act.

### Direct edits applied

- **`README.md`** [F-4]: `src/wm/context.lisp` has its own row ("the contexts,
  `current-context`, `presented-cell` and `showing-cell`, and the moves between
  contexts"); `presented-cell` is gone from the `wm.lisp` row. Deviation from
  PHASE-01/EX-5's no-other-prose rule, noted here.
- **`t/cell.lisp:267-269`** [F-12]: the comment now states the one case the test
  exercises — the guard runs before the membership test, so a window this WM does
  not hold still signals.
- **`commitment-ledger.toml`** [F-7, F-13]: C-07, C-17, C-18, C-22, C-24 and C-25
  carry their variances in `note`. No quote was falsified; the rows now say what
  the slice's own records say.
- **`notes.md`** [F-15]: the harvest lists `CHR-032` and `CHR-033` beside
  `IMP-134`, so PHASE-05/EX-5's list is literally met.

### Governance-adjacent records (their own verbs)

- **`IMP-114`** [F-8, F-9]: `(current-cell wm)` → `(presented-cell wm)` (its bare
  line numbers are gone too — the memory that says to cite symbols, not lines,
  applies to this item), and the pass sites it owns now name `write-float-box`'s
  `plan-inputs` read and `split`'s `set-hint`.
- **`mem_01a25df6c5297322887b5672226b51c0`** [F-8]: the `pin` snippet calls
  `(presented-cell)`; two drifted line numbers dropped for the same reason.
- **`CHR-032`** [F-10]: carries both refusal branches, the neutrality argument to
  re-test rather than recount, the untestable positive path, and the float half of
  the invariant that no property test covers.
- **`CHR-033`** [F-11]: carries `SPEC-001:23-24` and REQ-027 AC-1's guarded-reader
  lists, for the next spec touch.
- **Selector registry** [F-5]: `scripts/perturb-defaults.lisp` added,
  `intent = "design-target"`, with a note naming ISS-034 and POL-002's evidence.
- **New memory** `mem_01a261cb3cf773b2894a05b72fbd8d7f`: a `scope-relevant`
  selector never classifies a delivered path — the trap that cost two rounds here.

### Correction to this brief

- The F-5 item says `intent = "scope-relevant"`. That is wrong: conformance
  classifies a delivered path only against a `design-target` row; a scope-relevant
  row keeps a glob off the undelivered axis and classifies nothing. The registry
  now says `design-target`, and `doctrine slice conformance 25` reads **undeclared
  8, undelivered 0, conformant 32** — the eight undeclared are the `.doctrine/`
  records and `notes.md`, the slice's own writes, not source.

### Held for the user's design act (run locked at rev 63)

Design prose, per-slice surface, one crossing:

- **F-1** `design.md:169-171` — `swap-last`'s "two different questions".
- **F-2** `design.md:156-167` + `src/wm/context.lisp:60-70` — the WM-thread note.
- **F-3** `design.md:554`, `:599` — `REV-026`, not `doctrine spec edit`.
- **F-6** `design.md` file table — `.doctrine/requirement/027` and
  `scripts/perturb-defaults.lisp`.

Plan acts, not a reconcile surface:

- **PHASE-05/EN-2** [F-3] names a verb that cannot edit prose; the repair is an
  appended criterion recording the variance.
- **PHASE-02/EX-1** [F-2] is met by landing F-2's sentence, not by renumbering.

### Verification after the writes

`just lint` 0 warnings; `just test` 12553/12553, 0 fail, exit 0.

### Amendments applied (user assent, 2026-12-11)

Put to the user as amendments 1-4 plus two plan records; their reply was
"agreed", and this section is the account of that act.

- **F-1** `design.md:171-175` — `swap-last`'s paragraph now asks "which window
  *this context* showed last" and "the cell that *shows* the focus", and says the
  answers coincide while one context is presented, which is the coincidence the
  split retires.
- **F-2** `design.md:149-151` and `src/wm/context.lisp:68-70` — the block's
  docstring and the code carry the WM-thread sentence ("the same guard, taken
  before the membership test — and names CALL-IN-WM"), so `:180-181`'s
  "only the WM-thread note" is true of the block. PHASE-02/EX-1's last clause is
  met, and `commitment-ledger.toml`'s C-07 quote follows the block.
- **F-3** `design.md:558` and `:605` — the verb is the revision chain (REV-026),
  not `doctrine spec edit`, with the reason. PHASE-05 gains an appended `VA-4`
  recording that `EN-2` named a verb that cannot do the job.
- **F-6** `design.md:559-560` — the file table gains
  `.doctrine/requirement/027/requirement-027.toml` and
  `scripts/perturb-defaults.lisp`. The `window-cells` citation is corrected to
  `src/wm/context.lisp:118` (the resolver this slice inserted moved the `defun`),
  which `plan.md` had recorded for reconcile rather than edited under the lock.

`doctrine design adopt` refuses a locked run and names the policy instead: "at
reconcile, edit design.md directly and do not adopt". The run stays at revision
63 with the document amended; PHASE-02 and PHASE-05's progress logs carry the
same account.

Line citations in `notes.md`, `plan.md` and `orchestration.md` that pointed into
the amended regions were re-mapped, and two ambiguous ones were given their file
(`plan.md:151`, `wm.lisp:562`, `t/context.lisp:713/765/806`).
