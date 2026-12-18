# Review RV-246 — reconciliation of SL-036

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit, self-audit (one agent in both roles), of SL-036 on the
workspace `sl036-audit` at `5aab3f31` (main's SL-036 work plus three fixes made
at audit by the user's rulings: `5ad398d0`, `6c3ea64e`, `13e141ce`). Each phase
and both checkpoints were reviewed as they landed (RV-239, RV-243 and the
phase reviews in the notes); this pass does not repeat them.

Lines of attack:

1. The closing runs on current code (EX-2 of PHASE-11 asks again after any
   change of `src`): gate, integration, `just perturb` (POL-002).
2. The slice's own list of what reconcile owes (notes, PHASE-11 § What
   reconcile owes), each item to a finding with its write surface.
3. The user's audit rulings (2026-12-18), each a design change to record:
   resize on a shaded bar blocked; `*double-click-interval*`; ISS-054;
   RSK-012 accepted.
4. Where the design is silent, the behaviour as built (notes § Where the design
   is silent): each item aligned, tolerated or recorded.
5. `slice conformance`: undeclared and undelivered paths.
6. VH-2's findings outside the slice: IMP-181 (config traits), IMP-182
   (centred master-stack).

Invariants held: STD-001 (no test reads the user's config), STD-002, POL-001,
POL-002, DEC-316/DEC-343 as amended, the design's key tests table (EX-3).

## Synthesis

SL-036 does what its design says. Each phase was reviewed as it landed, and the
two checkpoints (RV-239, RV-243) were concluded. The user ran VH-1 (the upgrade
of the live session, CHR-045) and VH-2 (24 steps over bars and gestures) and
reported both passed on 2026-12-18.

VH-2 turned up three things outside the slice. None of them is a defect of SL-036:

- Step 4 first failed because of the user's config. It rebuilt master-stack's
  traits slot by slot and lost `:collapses` and `:style-params`, so every bar
  was 0 high. IMP-181 adds `rule-traits-with`, and the config now uses it.
- A centred master-stack becomes two columns when its master is minimised. That
  is DEC-316 and DEC-343 together, as designed. The user parked the question as
  IMP-182.
- Step 21's premise was wrong: mpv sends no minimise request at startup. Orrery
  honours the request at run time.

The user's rulings at audit changed the code in three places (F-6), and reading
one of those fixes turned up F-9. Its fix put the restore in `move-to-context`,
so one path serves `move-window` and `toggle-floating`. Nine findings: two fixed
now (F-4 at close, F-9 in code), seven for reconcile. No blocker.

Accepted trade-offs:

- RSK-012 (a release river never reports) and its touch case.
- C-252 and C-253: a press on a client's own surface reaches the client, and any
  button clicks a bar.
- Conformance noise from concurrent sessions' commits in SL-036's recorded
  ranges (F-8).

Standing risk: the live session runs format 7 or later, and every promotion
after SL-036 has had its own conversion chore (CHR-046). IMP-179 tracks the
missing check of the user's config at promotion, the class of break VH-2 met
twice.

## Reconciliation Brief

### Per-slice (direct edit)

- design.md, from F-5: the seven wording corrections listed in F-5 (`bar-extent`
  floors at 0; a double mirror can leave a bar before the master (RV-235); the
  one-pixel half-pixel case (IMP-176); `title-p` on a press region and a press; a
  container's bar focuses the last used open window (SL-029's test changed on
  purpose; capability tests expect `:minimize`); a lost hold includes a shade
  changed and changed back, or a float replaced by one of the other shade; a
  request is acted on in queue order, but at once for a window not yet adopted).
- design.md, from F-6 and F-9: § Clicks, double-clicks and drags: a resize press on
  a shaded float's bar starts nothing; the interval is
  `orrery:*double-click-interval*`, 300 ms by default; a touch press while the
  mouse holds a float is a known limit (RSK-012). § Scope of the occurrence: a
  move (`move-window`, `toggle-floating` from an overlay) into a context that
  already holds the window minimised opens that occurrence, as an arrival lands
  open (ISS-054).
- design.md, from F-7: a short "Left to the build" list of the five silent
  behaviours in F-7, as built.
- Selector registry, from F-8: `doctrine slice selector add` design-target
  selectors for `src/commands/tiers.lisp`, `src/model/lists.lisp`,
  `scripts/perturb-defaults.lisp`; `doctrine slice selector rm` for
  `src/model/neighbour.lisp`. Mirror the change in design § files.

### Governance/spec (REV)

- SPEC-002, from F-1: the `:minimised` mark; the `:collapses` trait, with the
  evaluator's bar for a rule without it; the shared fixed-extent split (DEC-316);
  master-stack's columns (DEC-343); strip requests and turned bars (DEC-324);
  `:bar-minimised` (DEC-346).
- SPEC-003, from F-1: suppression and who skips it; explicit focus restores
  (DEC-328); container activation (DEC-331); arrivals and moves land open
  (with F-9).
- SPEC-005, from F-1: the facade's `minimise`, `restore-last`,
  `detach-minimised`, `rule-traits-with` (IMP-181) and `*double-click-interval*`;
  the `:collapses` trait for a user's rule.
- SPEC-006, from F-1 and F-6: presses on bars, the double-click and its
  interval variable, the drag threshold, held float bars, a resize on a shaded
  bar refused, the ignore interval after a restore.
- PRD-002, from F-2: minimised, shade, fold, shelve, suppressed.
- Decisions, from F-3: DEC-034, DEC-154, DEC-156, DEC-193, DEC-194 (format 7),
  DEC-250 (renamed functions), DEC-326; and DEC-344, from F-6 (the interval is a
  variable, 300 ms by default).
- RSK-012, from F-6: the touch case of a held float bar accepted.

### At close

- ISS-048 resolved as fixed (F-4).

## Reconciliation Outcome

The user agreed to every write below on 2026-12-18 ("agree").

### Direct edits applied
- design.md (F-5): the seven wording corrections: `bar-extent` floors at 0; two mirrors can leave a bar before the master (RV-235); the one-pixel case (IMP-176); `title-p` on a press region and a press; a container's bar focuses the last used open window; the wider lost hold; a request acted on in queue order, at once before adoption.
- design.md (F-6, F-9): § When each one acts gains the refused resize on a shaded bar and the touch limit (RSK-012); § Recognition makes the interval `orrery:*double-click-interval*`, 300 ms by default; § Windows that arrive gains the move into a context that holds the window minimised (ISS-054).
- design.md (F-7): § Left to the build lists the five behaviours as built.
- Selector registry (F-8): `src/commands/tiers.lisp`, `src/model/lists.lisp`, `scripts/perturb-defaults.lisp` added as design targets; `src/model/neighbour.lisp` removed. § Code impact mirrors it.
- DEC-034, DEC-154, DEC-156, DEC-193, DEC-194, DEC-250, DEC-326 (F-3) and DEC-344 (F-6): a dated reconcile note each.
- RSK-012 (F-6): the touch case recorded as accepted; the risk stays open for the mouse case.

### REVs completed
- REV-043 (`reconcile-sl-036`): done. SPEC-002, SPEC-003, SPEC-005 and SPEC-006 describe minimising (F-1, with F-6 and F-9); PRD-002 defines minimised, open, suppressed, shade, fold and shelve (F-2). Narrative in revision-043.md.

### At close
- ISS-048 resolved as fixed (F-4).

Reconcile pass complete — handoff to /close.
