# Review RV-297 — reconciliation of SL-050

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Conformance audit of SL-050 (the picker's rows kind) at main 2f2e50c6, read
from jj workspace `.worktrees/sl-050`. Not a dispatched slice; no candidate
branch.

Lines of attack:

- Design sec-2/sec-3 against `lib/flow.luau` and the rows wiring in
  `pick.luau`: one input seam, busy/finished guards, tickets and `opens`,
  close, start failures, refresh, two-callback replies, list growth.
- The legacy kinds (EX-4 "behave as before") against PHASE-04's changes to
  `render`/`pendingId`, `finishRename` and `runAll`.
- Post-lock drift: DEC-454 edits to design sec-3/4/6, the design-run
  snapshot, the commitment ledger, sec-7 and the slice selectors.
- Implementation clarifications that design does not yet say (PHASE-01 D1,
  PHASE-03 D1-D5, the autonomy log's "flag for audit" lines).
- Evidence: `slice conformance`, `slice verify-vt`, `just gate`, the VT-2
  negative control (RV-288 F-9), the VA/VH records in notes.md.
- Config (sec-5) read against `~/.config/orrery`.

Invariants held: EX-5 (no change under `src/` or `t/`); DEC-388 (decisions in
leaf `lib/` modules, panel by hand); POL-001, POL-002; STD-002, STD-004.

Evidence gathered this pass: `nix develop -c just gate` green at 2f2e50c6
(30,677 checks; Luau flow 45, rank 5, request 28, rows 56; lint 0 warnings).
`slice verify-vt 050` all PASS. VT-2 negative control rerun in a scratch copy:
a `Rows.reply` that only decodes fails rows_test 4 and flow_test 3. A pi
(deepseek-flash) first pass over the seam; each of its claims was checked
against the code before it was raised here.


## Synthesis

**Closure story.** SL-050 delivers what its design promised: a generic `rows`
kind whose decisions live in leaf modules (`lib/rows.luau`, `lib/rank.luau`,
`lib/request.luau`, `lib/flow.luau`) with Luau tests, and a thin panel in
`pick.luau` checked by hand (DEC-388). The flow state machine matches sec-2:
tickets per slot, the `opens` guard, close, start failures, refresh and the
action list all hold in code and in tests (`flow_test` 46). The DEC-454 scale
remedies keep every callback within noctalia's 25 ms budget (largest 13.9 ms
at 3,900 rows, 19.9 ms at the 1 MiB cap). The routed RV-288 findings closed
against their criteria (F-9: the VT-2 negative control was rerun at audit,
because its result had never been recorded; F-11: VA-1's two negative
controls).

The audit found three small panel defects (F-5 queued callbacks while busy,
F-6 list growth during the action list, F-7 a doubled toast), and one contract
gap the hand check had passed over (F-11: `mark` must be a Tabler icon name;
the zmx picker drew a skull for every state). All four were fixed in this
audit, and the user saw each fix work on the promoted build. The remaining
findings are drift: the design text and derived artefacts lag the code
(F-2, F-3, F-4, F-9, plus the design halves of F-7 and F-11), and one evidence
record was wrong (F-1, fixed by re-recording the source deltas).

**Standing risks.**
- F-8 (tolerated): the legacy kinds' `pendingId` is now consumed by whichever
  reply draws first. Harmless while no legacy kind orders by name; a future one
  that does needs it consumed on the source reply.
- The 1 MiB `runAsync` cap bounds a file source near 7,000 rows; larger
  repositories show a truncation problem (IMP-229).
- The close residue (DEC-440): an action whose reply was queued before Escape
  still runs. Accepted and documented in the README.
- Unconfirmed: a promote that changes `capture_keys` may need the noctalia
  plugin disabled and enabled again before the new chords arrive.

**Tradeoffs consciously accepted.**
- DEC-454's design edits went straight into design.md after lock (user ruling),
  which leaves the design run and the commitment ledger to be refreshed at
  reconcile (F-3), not during implementation.
- A Delete reports failure by notification, not the problem line, because its
  reload clears the problem line at once (F-7).
- Panel-side fixes (F-5, F-6) rest on the user's hand check, not unit tests,
  per DEC-388.

**Evidence.** `nix develop -c just gate` green after the fixes and rebase
(30,678 checks; Luau suites all pass; lint 0 warnings). `slice verify-vt 050`
all PASS. `slice conformance 050`: 9 conformant, 0 undelivered; undeclared only
the rank files (F-2) and doctrine records inside PHASE-01's span. EX-5 holds:
no SL-050 commit touches `src/` or `t/`. `scripts/check-config` loaded the
committed config clean. Default-perturbation run: see the conclude basis.

Follow-ups filed here: IMP-233 (a command to reload the project registry;
config). Existing: IMP-226, IMP-229, IMP-230, IMP-231, ISS-074.

## Reconciliation Brief

### Per-slice (direct edit)
- **Selectors (F-2):** `doctrine slice selector add` contrib/noctalia/picker/lib/rank.luau and contrib/noctalia/picker/test/rank_test.luau, intent design-target (the load-bearing change; conformance reads it). Mirror both in design sec-7's code-impact table.
- **Design run and commitment ledger (F-3):** design.md is the truth (user ruling: post-lock edits go straight in). Bring the design run's snapshot into line with design.md (re-adopt, or record it superseded for sec-3/4/6), and add quoted DEC-454 commitments to commitment-ledger.toml (lean row code, `Rank.top` top-80 in every kind, the two-callback rows reply, selection by id within the top 80), satisfied by PHASE-01/EX-7, VT-3 and PHASE-04/EX-9. The same refresh must also cover this brief's other design edits.
- **design.md sec-3 Rows row (F-4):** a start failure reaches `Rows.reply` as `{ started = false, argv = ARGV }`; `Rows.reply` and `sourceItems` return items, or nil and a problem.
- **design.md sec-2 Keys (F-4):** a row click is Enter on the clicked item; entering the action list starts an empty query.
- **design.md sec-2 Tickets (F-4):** starting a Delete drops an outstanding rows ticket.
- **design.md sec-3 Flow row (F-4):** `Flow.view` also gives the items and the query to rank and draw.
- **design.md sec-2 Refresh (F-4):** a rows reply keeps the selection by id in every mode but the action list (busy included), else by position, clamped.
- **design.md sec-2 Busy and finished (F-5, as built):** a click or input callback queued before the busy render is dropped at the panel (`clicksOn()`, `view.input`), so it moves nothing.
- **design.md sec-3 list height (F-6, as built):** the list grows on the first render that draws the rows, so rows that arrive during the action list grow it on return.
- **design.md sec-2 Starting a command (F-7):** a Delete's failure is reported once, by notification (the panel's stderr toast, or Flow's notice when nothing was shown); its reload clears the problem line, so the problem line is not used for it.
- **design.md sec-1 row table (F-11):** `mark` is a Tabler icon name or a `U+XXXX` codepoint; other text draws noctalia's missing-glyph skull; default `note`. Drop "the hand check also shows it as a badge; the user picks": the user chose the lead glyph.
- **design.md sec-5 (F-9):** pick-zmx-session refreshes every 2 s with or without a project; bin/project-files remembers the hidden flag in a state file and the opener starts the flag from it; *file-actions* entries may name extensions, and the first match is the default; the Emacs action prefers the context's frame; a "leaf in a terminal at the root" action; zmx-rows marks are Tabler names (F-11).
- **notes.md:** the Harvest section (audit tail, done in this pass).

### Governance/spec (REV)
- None required by a finding. DEC-434..440 and DEC-454 match the code as built. DEC-435 (row contract) could gain the `mark` rule (F-11); decisions amend by a dated knowledge edit, not a REV, so reconcile decides whether to append it.
- Spec coverage: no tech spec covers the noctalia plugin (design sec-7). Per CLAUDE.md, reconcile asks the user about `/spec-coverage-assessment`.

## Reconciliation Outcome

The user agreed to every edit below on 2026-12-24.

### Direct edits applied
- **Selectors (F-2):** `lib/rank.luau` and `test/rank_test.luau` registered as design-target; mirrored in design sec-7. `slice conformance 050`: 11 conformant, 0 undelivered.
- **design.md sec-1 (F-11):** `mark` is a Tabler icon name or a `U+XXXX` codepoint, default `note`; the "user picks" note dropped.
- **design.md sec-2 (F-4, F-5, F-7):** Keys (row click is Enter; the action list starts an empty query), Busy and finished (callbacks queued before the busy render are dropped at the panel), Tickets (a Delete drops the rows ticket), Starting a command (a Delete's failure is notified once, not on the problem line), Refresh (selection by id in every mode but the action list).
- **design.md sec-3 (F-4, F-6):** `Rows.reply` and `sourceItems` return items or nil and a problem, with the start-failure shape; `Flow.view` gives the items and the query; the list height grows on the first render that draws more rows.
- **design.md sec-5 (F-9, F-11):** project-files remembers the hidden flag; file-actions extensions, the Emacs frame preference and the leaf action; zmx-rows marks are Tabler names; pick-zmx-session refreshes with or without a project.
- **Design run (F-3):** left locked at rev 76. `design adopt` refuses on a locked run and says to edit design.md directly at reconcile, so design.md is the record from DEC-454 on; the run's review_pass (RV-292) stays stale by design.
- **commitment-ledger.toml (F-3):** 13 rows whose quotes no longer matched design.md (four from DEC-454's post-lock edits, nine from this pass) retired by intent variances, each restated as a successor (C-96..C-108). New rows C-109..C-117: DEC-454's lean row code, `Rank.top`, top 80 in every kind, the two-callback reply and selection within the top 80; and this pass's additions (Delete drops the rows ticket, the Delete notice, the `Rows.reply` contract, the hidden-flag state file). Proof added: PHASE-01/VT-3 proves PHASE-01/EX-7. Every governing quote now matches design.md.
- **notes.md:** Harvest stamped at reconcile entry (c6b9143d).

### Knowledge
- **DEC-435:** dated amendment (2026-12-24) records the `mark` rule (F-11) and the lead-glyph outcome.

### REVs completed
- None. No governance or spec item: DEC-434..440 and DEC-454 match the code as built.

### Withdrawn / tolerated
- F-8 tolerated (legacy `pendingId` consumed by the first reply that draws); risk recorded in the Synthesis and the harvest.
- F-1, F-5, F-6, F-7 (code halves), F-11 (code half): fixed during audit; nothing to reconcile beyond the design text above.

### Spec coverage
- The user chose to run `/spec-coverage-assessment` for the noctalia plugin, which no tech spec covers (design sec-7).

Reconcile pass complete; handoff to /close after the coverage assessment.
