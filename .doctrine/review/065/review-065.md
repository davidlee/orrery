# Review RV-065 — reconciliation of SL-013

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Subject: SL-013 on main's line (main = d7a3812d; code 09b261f7, 7b8bff16,
2ca9966d, 32dd42c4, 7a1e9c9a, 6634fc2b, 407e47ca), audited in the jj workspace
`.worktrees/sl-013` while the default workspace runs SL-014. Not a dispatched
slice: no candidate branch.

Pre-reading: handover.md; design.md (locked); plan.toml; commitment-ledger.toml
(148 rows, variances C-28, C-137); notes.md § Harvest, § Implementation run,
§ Autonomy log; orchestration.md § Run progress.

Lines of attack:
1. Commitments realised in code, not only claimed by the plan: every
   commitment-ledger row checked against src/ and t/ (three pi judgement
   workers by range; the auditor verified their cited evidence and their one
   out-of-range observation).
2. Path conformance: the delta registry re-recorded against main's line, then
   `slice conformance` read (undeclared and undelivered).
3. Gates: just test, lint (twice), integration, style-independence, perturb
   (POL-001, POL-002); `slice verify-vt`.
4. The run's self-declared variances (autonomy log; handover § Audit focus):
   exports against EX-9 and EX-10, plan literals, tree-child, VT keyword
   squashes, PHASE-06's two branches, the hit-tile guard.
5. Seams with SL-012 after the merge rebase: tree-swap-items marks (EX-4); the
   pointer drag under a zoom (QUE-009).
6. Ids minted off the default line; open items handed on (DEC-149, IMP-053,
   RV-055 F-14, QUE-009/IMP-088).

Invariants held: ADR-003 (pure decisions below, appliers above); ADR-004 §6
(the shown plan is the stored plan); ADR-002 (zoom requests only in a manage
sequence); DEC-141..DEC-157 as the design states them; STD-001..STD-003.
RV-054..RV-057 are concluded and not reopened.

## Synthesis

**Closure story.** SL-013 delivers what its locked design commits to. Each
window occurrence (its `child` in a cell's tree) carries maximised and
fullscreen marks. Every edit rebuilds a child through `child-with`, so marks
survive tree edits. `show-zoom` derives the shown plan from the rule plan at a
single seam. The client is told about zoom changes inside the manage sequence
(`zoom-operations` from `arrange`). The four river request handlers only
translate events. The user's toggles (Super+f, Super+m) change the focused
occurrence only. All 148 commitment-ledger rows were checked against the
shipped code and tests. None diverges. Two rows (C-25, C-71) are realised by
the code's structure or a docstring rather than by an assertion. C-138..C-141
are governance rows deferred to reconcile. The host gate on this line is
green: test 5413 / 0, lint 0 (twice), integration 874 / 0, style-independence
pass, perturb 16 / 16, `verify-vt` 25 / 25. VH-1 passed live
(user, 2026-12-07).

**What the audit changed.**
- The delta registry: re-recorded against main's line (F-1).
- The zoom-inputs exports: five public names with no user outside `orrery.wm`
  dropped, by the user's choice (F-4). This departs from PHASE-03/EX-10's
  list. The variance goes on the commitment ledger.
- IMP-088's body: it now names why a drag on a zoomed window does nothing
  (F-6).

**Standing risks.**
- *Drag under a zoom (F-6, IMP-088).* The no-op QUE-009 settled holds only by
  accident. `drag-start-site` finds no target and no edge on a zoom rect, and
  `drag-finish` compares the shown plan with `fresh-plan`'s rule plan, so a
  drop never runs. No test pins either guard. A change to SL-012's drag code
  could start swapping or resizing under a zoom unnoticed.
- *Governance lag (F-8).* Until reconcile lands the REVs, ADR-004 §1 omits
  marks and REQ-019 forbids what the code now does on purpose (a fullscreen
  window over the bar).
- *Ids (F-12).* IMP-088 and RV-065 exist only on this workspace's line. Close
  re-checks them against the default workspace before landing.
- *`hit-tile`'s visibility guard* is covered only by SL-012's pointer tests.
  On a real shown plan, the zoomed window wins every overlap.

**Tradeoffs consciously accepted.**
- `laid-out-output` stays internal. Tests reach it with `orrery.wm::`, as 20
  test files do for other internals (F-3).
- RV-055 F-14: `*client-maximize*` changed at the REPL leaves an already-set
  maximise flag in place. The docstring and design state this limit, and the
  user's `:off` mark overrides the flag (F-13).
- REQ-015's floating half stays with IMP-053. REQ-015 stays pending (F-9).

**Where to look.**
- Route: river event → `client-requests` (src/wm/wm.lisp) → window flag and
  per-cell marks → `arrange` → `replan :zoom` (src/wm/cell.lisp) →
  `show-zoom` (src/model/plan.lisp) → `zoom-operations` → requests.
- One behaviour: `show-zoom` returns the rule plan itself (`eq`) when the
  cell's active window shows no zoom. It also copies every hidden entry slot by
  slot. t/plan.lisp's `differing-slots` (t/fixtures/plans.lisp) catches a slot
  added later.
- Sources: `doctrine show DEC-157` (two mark dimensions, per-dimension
  override); `doctrine show DEC-149` (the reconcile follow-through);
  `doctrine show QUE-009` (the drag answer); `doctrine show IMP-088` (the pin
  still owed).

## Reconciliation Brief

### Per-slice (direct edit)

- F-2: the load-bearing change is the selector registry. Run
  `doctrine slice selector add 13 orrery.asd src/model/rule.lisp 't/fixtures/*.lisp'`
  with intent design-target. Mirror it in slice-013.md § Affected surface: add
  those three, and note that direction.lisp, neighbour.lisp and
  src/session/keymaps.lisp were read but not edited.
- F-3, F-4: append realisation variances to commitment-ledger.toml on C-135:
  - PHASE-04/EX-9: `laid-out-output` stays internal (tests use `orrery.wm::`).
    `record-lost-fullscreen` (orrery.river) and `window-cells` (fixtures) are
    exported instead.
  - PHASE-03/EX-10: the zoom-inputs family is not exported, because nothing
    outside orrery.wm uses it. Basis: RV-065 F-4, the user's choice on
    2026-12-07.
- F-5: design.md § Ordering with SL-012 gains the settled outcome. A Super+drag
  (swap or resize) on a window showing a zoom does nothing (QUE-009, the user's
  live check, 2026-12-07). IMP-088 owns the test that pins it.
- F-7: design.md (line 425) replaces `src/river/river.lisp:83` with the
  handler's name, `river-output-v1-removed`.

### Governance/spec (REV)

- F-8 (DEC-149):
  - ADR-004 §1: REV modify. The tree also holds per-occurrence mode marks on
    each child.
  - REQ-019: REV modify. The acceptance criterion excepts a window shown
    fullscreen.
  - DEC-137: add the link "amends DEC-027 and REQ-014". "Visible" means visible
    in the rule plan.
  - DEC-146: add the link "amends DEC-041 and DEC-043". There are no rings for
    a shown fullscreen window.
- F-9: REQ-015 gets no status change. It stays pending until IMP-053 delivers
  the floating half. Record coverage for the tiled half if the project's
  coverage practice asks for it.

## Reconciliation Outcome

Reconciled 2026-12-07; user assent "agreed" (with: rebase onto `main`, IMP-088 option b, REQ-014 note direct).

### Pre-step
- The SL-013 line was rebased from `d7a3812d` onto `main` (`021e9ead`, SL-012 closed) to avoid an id collision with REV-013 and to bring in SL-012's drag-under-zoom guard. One conflict: QUE-009's `answer`, merged (SL-012's mechanism and test + the user's live check). `main` itself is unchanged.

### Direct edits applied
- F-2: selectors added (`orrery.asd`, `src/model/rule.lisp`, `t/fixtures/*.lisp`, design-target); the explicit `t/fixtures/requests.lisp` selector removed as shadowed by the glob. `slice conformance 13`: 0 undeclared, 0 undelivered, 29 conformant. slice-013.md § Affected surface mirrors it and lists the files read but not edited.
- F-3, F-4: commitment-ledger.toml gains two realisation `[[variance]]` rows on C-135 (PHASE-04/EX-9, PHASE-03/EX-10).
- F-5: design.md § Ordering with SL-012 records QUE-009's settled outcome: no drag starts under a zoom (`drag-start-site`, SL-012 RV-064 F-11; pinned by `t/drag-session.lisp`).
- F-7: design.md § output removal names `river-output-v1-removed` instead of `src/river/river.lisp:83`.
- F-6 / QUE-009 follow-up: IMP-088 narrowed (triaged) to the remaining seam, `drag-finish` comparing the shown plan with a rule plan; the pin it first asked for is delivered on `main`.
- F-8 links: dated amendment notes on DEC-027 and REQ-014 (→ DEC-137) and DEC-041 and DEC-043 (→ DEC-146).

### REVs completed
- REV-014 (`reconcile-sl-013`): done — ADR-004 §1 adds per-child zoom marks; REQ-019's criterion excepts a window shown fullscreen (F-8, DEC-149). Rationale in revision-014.md.

### Withdrawn / tolerated
- F-9: REQ-015 stays `pending` until IMP-053 (floating half). No coverage recorded for the tiled half, as in SL-012.

Reconcile pass complete — handoff to /close.
