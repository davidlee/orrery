# Notes SL-045: Move a floating container to another context; send a run to a pad as one

Durable per-slice scratchpad — tracked in git.

## Design surface triage (design run rev 5, 2026-12-21)

Evidence: `research/research.md` round 1 (gitignored; ✓ rows verified).

### Open questions (the run's inquiries)

- **OQ-1** `pin`: does it send the selection too, as `send-to-pad` will? Both
  go through `send-to-overlay`.
- **Primitive shape.** A whole-entry move beside `move-window-to-context`, or
  a floating branch inside `move-items-to-context`? What does it return
  (outcome keyword, or the windows that arrived)?
- **OQ-3** The destination already holds some windows: DEC-210 applied to an
  entry (drop them from the container, settle the remnant; all overlap means
  detach only).
- **OQ-4** Carry: the focus follows, and the selection stays on the moved
  container through `moved-container-selection`. Wording for DEC-214.
- **OQ-5** Moving out of a pin or pad into a sequence context: it stays
  floating (DEC-266, one-float precedent) or tiles?
- **Send a run.** Sending a selection to an overlay: which refusals stay
  (a root, an embed, no box), and how a run's outcome is reported
  (`warn-move-outcome` was written for one window).
- **OQ-2** Box across outputs: one cell per context today (DEC-093), and
  the box is stored in fractions, scaled and clamped when placed. Expected to
  resolve as a note: the box moves unchanged; IMP-004 owns per-output cells.

### Risks

- Departures: a pad at either end makes the move a pad operation (DEC-284).
  The new path must capture and settle as `move-window-to-context` does.
- Seats other than the commanding one: their occurrences in the source must
  go (DEC-216), and their focus must fall to a window that stays.
- `toggle-floating-in-context` returns T, not the entry. The send must find
  the new entry again (`holding-entry` on a window of the run).

### Assumptions

- No restore-format change: format 9 already stores a container in a floating
  entry (SPEC-004, DEC-353).
- The picker needs no request change if `send-to-pad` acts on the selection:
  the picker already runs `send-to-pad NAME` for the commanding seat.

### Constraining governance

ADR-004 (§7 floats beside the tree), ADR-005 (a cell per context × output),
DEC-257 (overlays draw floats only), IMP-122 (refuse a tiled arrival),
DEC-210, DEC-211, DEC-214, DEC-216, DEC-255, DEC-266, DEC-269, DEC-282,
DEC-318, DEC-319, DEC-326, DEC-347, DEC-350, DEC-351; SPEC-003; POL-001,
POL-002; STD-002, STD-005.

### Revisions owed

DEC-351 (its consequence), DEC-214 (the destination wording), DEC-282
(window → selection), SPEC-003 (the send and move command text).

## Revisions owed at reconcile (design run inq-8, 2026-12-21)

One REV, written at reconcile:

- DEC-351: consequence replaced (choice stands): DEC-393, DEC-394.
- DEC-214: "in the destination tree" → "in the destination, its tree or its
  float": DEC-395.
- DEC-282: "moves a window" → "moves the selection"; "writes neither slot nor
  flag" stays: DEC-393.
- SPEC-003: `send-to-pad`, `send-to-overlay`, `pin`, `unpin`,
  `carry-to-context`, `move-items-to-context`: DEC-393..397.

## Sufficiency review (orrery.61, design rev 19) → inq-9..12 (rev 22)

Four findings, all verified against source and accepted (user "yes"):

- inq-9: carry to a pad is `carry-to-pad NAME` (keeps the destination kind
  for the picker's "Create pad" row; checks before `ensure-pad`);
  `carry-to-context` refuses an overlay. DEC-395 amended.
- inq-10: float first only when some window will arrive; all-overlap
  detaches with no box. DEC-397 amended.
- inq-11: summons reach windows inside open floating containers; `summon-pad`
  takes an explicit target from `carry-to-pad`. DEC-398.
- inq-12: the whole-entry mover opens held destination occurrences for one
  window and for a group. DEC-399. Tiled-container difference: ISS-061.

Drafting note from the review: `unpin` of a group keeps today's behaviour:
reveal the destination float and follow it with the keyboard, also when the
current context's float tier starts hidden (`src/commands/tiers.lisp` unpin).

Revisions owed, added to the reconcile REV: DEC-283 (summon wording: grouped
floats, explicit target), SPEC-003 § Move (`move-window-to-context`'s overlap
contract now via `move-float-to-context`), DEC-395/397 amendments are in
place.

Added while drafting (run rev 59, RV-270): SPEC-003 also owes `window-place`
finding windows in hidden groups, `raise-or-run`'s one summon with a target,
and `carry-to-pad`. User rulings 2026-12-21: selected windows the destination
already holds are dropped from the source whatever the selection's shape, for
sends, moves, carries and `unpin` (DEC-394, DEC-397); a run or container
selected in an embed may be sent (slice Non-Goals).

## Further review passes (2026-12-21, after RV-271)

None needed before planning. RV-270 (orrery.61) covered every section and the
whole draft: 17 findings, verified. RV-271 (two pi reviewers, code fit and
behaviour) then found 13: 11 repaired, 2 rejected on evidence, all verified at
run rev 71 with no new defect.

For the plan: what the implementation has to prove, because prose settles it
poorly, is the order of history writes when the pad is shown
(`departure-order`), departures settling once per move (`with-pad-departures`),
and a pending claim during `carry-to-pad`.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-21 · plan approved by the user, slice ready, no phase started · on 03a5735

### Produced
- design run inq-1..12 settled — DEC-393..399 minted, DEC-210 adopted, two notes (inq-7, inq-8)
- minted: ISS-061 — tiled-container moves keep held destination occurrences minimised
- `design.md` — seven sections; 18 design-target selectors
- RV-270 — review of the draft by orrery.61: all 17 findings verified; RV-271 — the reviewing pass by pi, all 13 verified, concluded
- user rulings recorded in DEC-394, DEC-397 and the slice's Non-Goals
- `plan.toml`, `plan.md` — six phases; `commitment-ledger.toml` — 100 commitments
- RV-273 (commitments, by pi), RV-274 (sequencing, by Codex) — plan review; all 17 findings verified
- research round 1 — `research/research.md` (gitignored), ✓ rows verified

### Learned
- none for memory: the gotchas found (carry-to-context to a pad errors; summons see only top-level floats; arrivals append to history) are recorded in DEC-395 and DEC-398 contexts

### Open
- PHASE-06/VH-1 needs the user: promote the build, then check the picker's four pad rows by hand
- REV owed at reconcile — see § Revisions owed at reconcile and § Sufficiency review, with its "Added while drafting" note (DEC-351, DEC-214, DEC-282, DEC-283, SPEC-003)
- ISS-061 — tiled-container overlap opening, outside SL-045

## Implementation run (super-orchestrator, 2026-12-21)

Preflight, before the first charter:

- **Baseline green** on the host at b461b252: unit 26 185 checks, lint 0 warnings, integration 196 tests.
  The unit check count varies by one between green runs.
- **Host gate, parallel**: `/tmp/claude-1000/s/254516808890/scratchpad/pgate.sh`, run from the tree: `just test`, `just lint` and
  `just luau-test` at once, about 20 s. `pgate.sh integration` adds `just integration`, about 25 s in all.
  The same recipes as `just gate`, in a fresh `nix develop`. test and lint each have a fasl cache of their own;
  integration uses the normal one. Logs in `pgate-logs/` beside it. One host gate at a time.
  Fallback: `nix develop -c just gate`.
- **pi**: both forms approved. In the write form `just test`, `just lint` and `just luau-test` all pass, no
  sandbox-only failures; run them at once, each compile with its own `XDG_CACHE_HOME` under `/tmp` (about 20 s).
  The read form cannot write to the repo. pi's caches are its own, so it cannot break a host compile, but its edits
  can: no host gate while pi edits.
- **Background tasks** are on and spawn depth is unset: a spawn wakes its parent.
- **Disk**: / is 99% full (25 GB free). Copies for controls go one at a time, and only their maker removes them.
- **Other writers**: SL-046 (design, `.doctrine/slice/046`, `.doctrine/review/272`, `275`) and
  `.doctrine/backlog/idea/039-…`, in this same working copy. Commit by explicit path.
- **Parked in advance**: PHASE-06/VH-1, the picker hand check, needs the user. No promotion, restart or live load.

### PHASE-01 (sub-orchestrator A)

Commit `ac9256db`. Gate 26354 checks, 0 failed, lint 0; integration 196 tests, 1318 checks, 0 failed.

- **VA-1.** `with-pad-departures` reduced to its body: every settling witness fails, those through
  `move-float-to-context`, `detach-held` and the one-window move. Settling forced after a refusal and after `:unchanged`:
  `a-refused-group-move-settles-no-seat` fails, for each of the three breakages alone too.
- **No red run.** pi's draft of the tests did not compile, and the rewrite first ran against the code; the controls
  stand in for the red evidence.
- **Controls** (in copies): 30 in all, each caught by a test. Among them: order read after the write (only the shown-pad case catches it),
  order from any cell, tree order, detach before the store, held windows not opened, pruning the unopened entry, an embed counted as held.
- **For later phases.** `move-float-to-context` gives a group no focus and does not select it, also when it settles to one
  window: the command must. `departure-order` sees only what SOURCE owns: windows a shown pin or pad also holds
  fall back to tree order. A floating container given to `move-window-to-context` as WINDOW now moves whole, where it was refused;
  no caller passes one (its contract is a window). `leaving-box` has no direct test yet; it is
  covered through the one-window move.
- **Test helpers** at the end of `t/floating-containers.lisp`: `moving-wm`, `move-whole`, `move-named`, `floated-in`,
  `stored-state`, `refused-p`, `place-context`, over `seated-wm`'s places (:base, :pins, :pad, :there).
- **Control runner** beside `pgate.sh`: `nix develop -c python3 ctl/ctl.py ctl/c1.py [names]`, six copies at a time, 25 MB each,
  removed after each run; it seeds from `cache-test`, so run the gate first.

Review passes:

| run | profile | outcome |
|---|---|---|
| tests | implement | stopped at the 280k context ceiling; coverage right, uncompilable, far too long; rewritten |
| code | implement | right structure; dropped `window-arrived` for a group's window sent to an overlay, and no test noticed; focus without the SEAT guard; both fixed, the first now tested |
| oracle and review | judgement | 11 findings: 6 fixed (tests), 5 tolerated or not a defect |

## Autonomy log
<!-- one line per envelope decision: phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · the tests are the sub-orchestrator's rewrite of pi's draft (1116 lines, did not compile, own WM builders; now about 330 on `seated-wm`) · a brief for the rewrite cost more than the rewrite · decided
- PHASE-01 · the fixture `seated-wm` also takes container literals and a further context "there"; `place-cell` names it; no existing test edited (EX-10) · one fixture per idea (STD-003) · decided
- PHASE-01 · `with-pad-departures` evaluates its context forms more than once, DESTINATION first; left, since all three uses pass variables · decided
