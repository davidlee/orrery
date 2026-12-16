# Notes SL-035: Layer visibility: a saved flag per tier, its commands and its query

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design surface triage (exploring, 2026-12-15)

Evidence: `research/research.md` (governance Thread 1, code map Thread 2,
cross-thread synthesis). Everything below cites that artefact unless stated.

### Constraining governance

- **DEC-281 / DEC-270** — a tier is one layer of one cell; a hidden pad is
  omitted from the shown cells and threading visibility into the plan was the
  rejected alternative. Lever for all three layers: omit the tier.
- **DEC-254** — a hidden tier is the absence of a tier, not suppression.
- **DEC-243** — query + setter primitives; toggle is sugar.
- **DEC-263 / DEC-284** — seat departures fall back by the drawn rule; pointer
  reset and preview abandonment run per seat after the write.
- **DEC-094 / REQ-038** — render hides windows with no plan entry; the cell's
  stored plan keeps every entry, rect kept.
- **DEC-295 / DEC-296 / DEC-290 / DEC-291 / DEC-194** — restore writes flags
  directly; format 4 → 5 starts fresh; booleans validated.
- **DEC-093** — one cell per context until IMP-004.
- **REQ-017, RSK-001, PRD-003** — hiding is not closing; hidden focus is the
  RSK-001 class; keys stay in the user's config.
- **ADR-002/003/004/005, POL-001/002, STD-001/002/003** — layered source,
  WM-thread state, pure decisions, zero warnings, perturbation gate, test
  conventions.
- Ruled out: DEC-256/DEC-267 (inherited through `compose-display`), DEC-260
  (chrome derived per tier), IMP-044/`:through` (stale reference), IMP-129,
  IMP-159, QUE-016, IMP-004, CHR-041.

### Shaping decisions (to be settled in design)

The inquiry map holds the six open questions as `inq-1` … `inq-6`
(`doctrine design tree SL-035`). In brief:

- inq-1 lever: tier omission (DEC-281) vs a placement state (IMP-127 sketch).
- inq-2 pinned cell placement under tier filtering.
- inq-3 own-floats flag ownership: per-context vs display-global.
- inq-4 pin write policy vs IMP-155 (pin/unpin are config-only).
- inq-5 running drag on a newly hidden tier.
- inq-6 command shape: parameterised setter vs three thin commands.

### Assumptions carried (agent-proposed)

- Tier omission reaches own floats only via the tier builder
  (`cell-tiers`/`context-layers`), not `display-cells`, because the presented
  cell still draws tiles.
- A hidden tier's windows stay held by their cell (membership is tier-blind);
  no orphan, no re-selection on re-show.
- Focus fallback is automatic through `owned-windows`/`seat-focus-history`
  once the tier is absent; pointer reset and preview abandonment are not.
- `:through` is a stale IMP-127 reference, not a design input.

### Risks

1. Omitting the pinned cell from `shown-cells` would misreport its windows as
   owned by the presented cell (`owned-windows` non-shown fallback).
2. `drag-live-in-p` tests cell membership, not tier presence — a running drag
   may operate on a window no tier draws.
3. `context-layers` carries two meanings (role capability vs current
   visibility); filtering inside it would conflate them.
4. Persistence shape follows the ownership decision; a wrong choice here
   reshapes the format-5 codec.
5. IMP-155 is open: the pin write policy names a command not in `src`.

### Open questions before design

See `inq-1` … `inq-6`; all blocking, awaiting user review.

## Inquiry answers (2026-12-16)

inq-1 and inq-2: DEC-315. inq-3: DEC-317. inq-4: DEC-318. inq-6: DEC-320.
inq-5: DEC-321. inq-7 (added on resuming): DEC-319. inq-8 (added in the check
before sufficiency): DEC-322.

- inq-8, from reading the code: `focus-window` finds no shown cell for a window
  in a hidden tier, switches to a context that holds it, and then `user-focus`
  does nothing, silently. `raise-or-run` goes through it.

- The rule that shows the floats lives in the commands. `toggle-floating-in-context`
  must not write visibility: `send-to-pad` and `pin` float a tile through it
  before moving it.
- SL-034 takes restart format 5, so this slice takes 6 and is built after it.

## For the design to state (2026-12-16)

From an outside assessment of the inquiry, checked against the code.

- **Departures**: widen the pad-only runner (`with-pad-departures`,
  `capture-` and `settle-pad-departures`) to every visibility write, and rename
  it. The preview rule must run when own floats hide; the pointer rule when pins
  do. Hiding own floats needs no pointer reset: the presented cell stays shown.
- **`show-tier` for the pad** shows the current pad without a focus request and
  refuses when there is none, as `(setf pad-shown-p)` does. `show-pad NAME`
  stays the summon (DEC-282, DEC-283). Put to the user with the sign-off.
- **One implementation**: the pad tier's predicate and setter are `pad-shown-p`
  and its SETF, and `hide-pad` goes through `hide-tier`.
- **Vocabulary**: a `tier` value is one layer of one cell (DEC-270). The commands
  take a tier's name, `:floats`, `:pinned` or `:pad`. State the mapping once and
  name the parameter so the two cannot be confused.

## RV-206: proposed answers, not yet on the ledger (2026-12-16)

Two pi passes raised 11 findings. The design was repaired at run revision 40
before the user paused the work ("hold up", no reason given). No finding is
disposed, and nobody has checked the repairs.

| Finding | Proposed answer |
|---|---|
| F-1 | Accepted, confirmed in the code. `design.md` § A drag ends with its tier. |
| F-2, F-4 | Accepted. § Moving and showing are separate, § The primitives. |
| F-3 | Rejected, from reading the code: `arrange` gives `replan` the windows the cell owns, and `show-zoom` passes over any other, so a hidden float has no zoom once replanned. A test for it was added to the design. |
| F-5 | Accepted. The keyboard table is corrected; the behaviour is unchanged. |
| F-6, F-7, F-8 | Accepted. § Code impact, § Key tests. |
| F-9, F-10, F-11 | Accepted. § Reconcile owes, § Cases that need no code, § The tier commands. IMP-019 already had its note. |

Confirmed by the user on 2026-12-16, with the Codex pass:

- showing pins moves the keyboard off a window that is also in the current
  context, and hiding them gives it back unless another was focused since;
- showing or hiding pins ends a tile drag when a pin is also a tile there;
- `unpin` takes the keyboard with the window, unlike the config's;
- carrying a float into a context shows that context's floats;
- `toggle-pinned-focus` does nothing from the tiles while pins are hidden.

The pi passes can be continued by session: code `02d35a97f1fda6409ce0cee500c8e616`,
gaps `eb56348bd1aa6eb890f80db0723e505d`. The user was offered a Codex review
(`gpt-6.2-sol`) and asked for pi first; Codex is neither agreed nor refused.

## RV-206: repairs checked and repaired again (2026-12-16)

pi checked the first repairs and found F-1 and F-4 to F-8 only partly done. The
design was repaired a second time, at run revisions 41 to 44, and both pi
sessions rechecked that. They agree on every finding except F-1, where three
points were answered as below; that last wording has not been rechecked. No code
was run. All eleven findings are answered on the ledger; Codex (`gpt-6.2-sol`)
verifies them and reviews the design afresh.

"Hold up" was about the agent's context size, not the design.

User's ruling on F-1 (2026-12-16): a tile drag goes on when an ordinary float is
focused, and ends when that float is fullscreen or maximised. QUE-009's answer
for a tile whose client asks for a zoom is kept.

Answers to the recheck:

- "A hide and a drag step in one batch end the drag on a stale zoom": wrong. The
  drag would have ended when the zoom was first arranged.
- "A swap drops under a float zoomed in the same batch": true and accepted. It
  acts on the tiles the user saw. The design says so.
- Which pinned tile ends a drag when pins show or hide: the wording was too
  narrow, and is corrected.

F-3 stays rejected: confirmed in `arrange` and `show-zoom`.

Sessions: gaps as above; code `65050e1bed63e310e366b2397b8fc9a4`.

## RV-206: the Codex pass (2026-12-16)

Codex (`gpt-6.2-sol`, thread `01a27c6c-51fa-7501-9b13-ad3a9a6dd22d`) verified
nine findings, F-3's rejection included, contested F-1, reopened F-10 and raised
F-12 to F-15. All six were valid on reading the code. The design was repaired at
run revisions 45 and 46. Codex verified five, contested F-15 and raised F-16 to
F-18; those four were repaired at revisions 47 and 48, and Codex is asked to
verify. The ledger holds the detail.

The third round verified F-15 to F-18 and raised F-19; the fourth verified F-19.
All 19 are verified and RV-206 is done. Codex's closing remarks on test coverage
went into the design after that, at revision 51; they change section 6's test
list only, and are why the run calls RV-206 stale.

User, 2026-12-16: a tile drag also ends when a fullscreen or maximised float is
drawn over the tiles without the focus. And the design listed too many WM-level
tests, so decisions are now tested as pure functions, with few tests over a WM.

### A further pass: none needed (2026-12-16)

Two pi reviewers and four Codex rounds have read the design, the last with no new
finding. All of it is reading: nothing was run. What is left to doubt is better
settled by tests during the build: the drag rules of section 3 over a real
event order, and river's stacking of two fullscreen windows, which was read in its
source and protocol. The test-list edits after the last round were not reviewed.

## Design locked; line rebased onto main (2026-12-16)

The user accepted the six sections and the design, and closed RV-206 as conducted,
knowing that section 6's test list was edited after the last round. The run is
locked at revision 57.

This line was then rebased onto `main`, which carries IMP-168 (pointer resize of
strip columns). No file was changed on both sides. Section 3 was checked against
it by reading, and stands: IMP-168 changes which edges a resize moves, not when a
drag ends, and the camera follows tiles only, so showing, hiding or focusing an
ordinary float does not move it.

ISS-045, a resize that ends when the strip's camera scrolls, is in `drag-live-p`
too. The user is fixing it. Read section 3's "the rest of `plan-current-p` applies
as before" against the fixed function when planning.

## Plan written and reviewed (2026-12-16)

Six phases, 279 commitments. RV-209 (commitments) and RV-210 (sequencing) were one
pi run each; 20 findings, none a blocker, all answered and verified, the repairs by
a third pi run. Both reviews were by reading.

Baseline on the start of planning: `just gate` green, 18235 checks, 0 lint warnings,
with ISS-045's fix in. `just integration` was not run.

DEC-325 (SL-036) bumps the restart format after this slice and reserves no number,
so format 6 is free.

The user approved the plan on 2026-12-16 ("approved"). Nothing is built yet.

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-16, for charters A to C (PHASE-01 to
PHASE-03). Operating sketch: `orchestration.md`. Main copy, jj workspace `default`,
from `6f313de4`.

- **User rulings** (2026-12-16): the sketch is agreed: five charters, the main copy, one
  Codex checkpoint after PHASE-03. This seat drives A to C and hands over; a fresh
  session runs the checkpoint review, then D and E.
- **Host gate** (authoritative): `nix develop -c just gate`. Baseline 18235/18235, lint 0
  warnings. `nix develop -c just integration`: 1203/1203, 95 s. Read the exit code.
- **pi forms** (probed): `implement` writes the tree; `just test` and `just lint` exit 0 there,
  so no sandbox-only failures. `judgement` is read-only. Both have sbcl, just, river,
  shellcheck, rg; neither has nix. A green `just test` log ends with a "fatal ERROR"
  from a test that compiles a bad form on purpose.
- **Env**: background tasks enabled; `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset;
  session in auto mode.
- **Other writers**: sessions on SL-026, SL-036 and SL-037 hold uncommitted `.doctrine`
  files here, and add more. None had changed `src` or `t` at the start.
- **Operator inputs**: none needed. No promotion from this line during the run.
- **Second seat** (2026-12-16): a fresh session, for the checkpoint (RV-216), then charters D and E. Env as above;
  Codex models listed again, `gpt-6.2-sol` still current for its tier. `src` and `t` unchanged since `524d71b4`.

## Review passes

### PHASE-01 (charter A, 2026-12-16)

Commit `e6cf98e5`, one for the whole phase. Gate 18262, lint 0; integration 1203. RV-211: nine findings, four fixed,
five tolerated; no repair to `src/`. Start revision `798089f9`, `.doctrine` only since the gated `6f313de4` (EN-2).

| pass | who | cost | outcome |
|---|---|---|---|
| red, the fact: bare slots, snapshot fixtures, rows | pi `implement` | $0.04 | right first time; 13 failures, each for its own reason |
| red, format 6: literals, refusals, demotion, restore | pi `implement` | $0.05 | right; three tests rewritten shorter by hand |
| green | sub-orchestrator | | smaller than a brief; green at the first run |
| oracle per clause | pi `judgement` | $0.07 | all met; its "no test" for `context-scalars` is wrong in effect, the codec tests cover what it would hide |
| review of the diff | pi `judgement` | $0.11 | found the demotion that negates the flag, and the stale line in `docs/session.md` |

Controls, each restored and compared with `cmp`:

| broken | caught by |
|---|---|
| the flag out of `context-facts-equal-p` (EX-1) | `snapshots-differing-in-a-saved-fact-are-unequal-under-both-equalities`, `a-change-to-each-saved-fact-is-written`, `each-saved-fact-triggers-a-publish`, `changes-that-send-no-event` |
| a demoted overlay keeps its flag; the flag negated | `a-demoted-overlay-shows-its-floats` (the negation once the table had a context saved shown) |
| the decoder takes any value; the key may be missing | `each-context-check-is-made` |
| a pad with it false accepted | `a-pad-with-hidden-floats-is-a-problem` |
| the encoder always writes T | `a-context-round-trips-with-its-floats-hidden`, `a-snapshot-rebuilds-from-its-saved-state-to-an-equal-one` |
| `state-snapshot` leaves it out | `a-snapshot-holds-the-contexts-in-order-by-reference`, `each-saved-fact-triggers-a-publish` |
| `build-saved-context` ignores it | `a-restore-keeps-hidden-floats-hidden` |
| a new context hides its floats | `a-new-context-shows-its-floats` and four more |
| `context-with` drops it | `snapshots-rebuilt-unchanged-keep-their-new-facts` and four more |
| the live literal drops it | `a-context-round-trips-with-its-floats-hidden` |
| the format stays at 5 | `the-restart-state-format-is-six`, `a-format-5-file-is-reported-and-starts-fresh` and one more |

For the phases that follow:

- The slot is `context-floats-shown-p`, setf-able, exported from `orrery.wm`. Its only writer is `build-saved-context`.
  PHASE-03's setter should be the next.
- Fixtures: `:floats-shown-p` in a snapshot's context literal (`live-context-of`, `context-with`), `:floats-shown` in a
  saved one (`context-literal`). Both default to T. `restored-contexts` does not report the flag (RV-211 F-5).
- `docs/session.md` names the current format and the one it refuses: the next bump (SL-036) edits it too.
- `docs/control-socket.md` § What isn't reported does not name the flag yet; PHASE-04/EX-6 owns that.
- **CHR-042:** the file's key is `:floats-shown`, after `:visited`, T in every context of a migrated file; the header says 6.

### PHASE-02 (charter B, 2026-12-16)

Four commits for the sketch's four steps, `6dbd51ea`, `71101ccc`, `1e9ee4d0`, `b425819e`, and one of repairs, `d3cc4d04`. Gate
18380, lint 0; integration 1203. RV-212: eight findings, five fixed, three tolerated. No test contradicted the design.

| pass | who | cost | outcome |
|---|---|---|---|
| 1, the rename to layers | sub-orchestrator | | smaller than a brief |
| red, what a swap compares and targets | pi `implement` | $0.06 | right; kept as written |
| red, what a drag's liveness compares | pi `implement` | $0.05 | right; the WM test and two tables folded by hand |
| red, the zoom | pi `implement` | $0.11 | right; five WM tests folded over `drag-after` and `focuses` |
| green, three times | sub-orchestrator | | each green at the first run |
| oracle per clause | pi `judgement` | $0.06 | all met; noted that no test told layers from cells |
| review of the diff | pi `judgement` | $0.13 | the same gap, a missing row, a stale docstring, a copied reading of the tiles; no wrong order of events found |

Controls, 17, each caught, restored and compared; the source identical afterwards:

| broken | caught by |
|---|---|
| the whole history compared; the history filtered by "is a float" | `a-tile-drag-outlives-a-history-that-differs-by-floats` (the second by its window of neither layer) |
| only the head compared; the history not compared | `a-drag-ends-when-a-tile-enters-or-leaves-its-history` |
| `:owned` ignored | `a-drag-ends-when-its-cell-no-longer-owns-the-window` |
| `drag-live-in-p` passes the windows held, not owned | `a-floats-drag-ends-when-a-tier-above-takes-the-float` |
| the floating input not compared | `a-drag-ends-when-a-float-is-added-removed-or-moved` and three WM tests |
| the camera compared for a resize; ignored for a swap | `a-moved-camera-ends-a-swap-and-leaves-a-resize-live` |
| `drag-target` over the whole plan | `a-swap-targets-the-tile-under-a-float-of-its-own-plan` |
| `same-tiles-p` over every entry; not asked by a running swap | `a-float-does-not-change-the-tiles-of-a-plan`; `a-tiles-own-zoom-ends-a-swap-and-leaves-a-resize` |
| `zoomed-float-drawn-p` through `drawn-tiers`; reading the last tier only | `zoomed-float-drawn-p-answers-for-each-display` |
| `settle-drags` not asking; ending every kind | `a-zoomed-float-drawn-over-the-tiles-ends-a-tile-drag` and the one without the focus; `a-zoomed-float-leaves-a-floats-drag-running` |
| the cells compared, not the layers | `a-drag-starts-only-when-every-tier-it-looks-through-is-as-render-drew-it` |

For the phases that follow:

- `shown-layers` reads `cell-layers`, and so do `display-tiers` and `owned-windows` (through `cell-tiers`). PHASE-03's filter in
  `cell-layers` reaches all of them, and the drags' `:owned`, with no change here.
- `drag-after` and `focuses` in `t/drag-session.lisp` give a drag and one sequence of work, and answer `:running` or `:ended`.
  PHASE-03/EX-6's pairs fit them.
- A tile in the primary seat's history ends its drag by the history when a tier above takes it. To see `:owned` alone, drag a
  float, or a tile from a second seat that the primary seat never focused.
- A fullscreen float marks the tiles of the stored plan not visible, so it ends a swap without `zoomed-float-drawn-p`. A
  maximised one does not; test the rule with that.
- Tests rewritten: `a-swap-drag-has-no-target-over-a-float-with-a-tile-beneath-or-not` and
  `the-tiles-of-a-plan-change-when-a-float-is-added-or-its-rect-changes` are replaced by the two named above; the last two
  checks of `drag-target-with-no-higher-tier-answers-what-it-answers-alone` now answer the tile;
  `render-records-the-shown-cells` became `render-records-the-layers-it-drew`.
- CHR-044's `40d1aff7` (the headless fixture) landed between this phase's commits, from another session. It shares no file
  with it, but the recorded delta (`28814c98` to `d3cc4d04`) holds it, and audit's conformance will show its three files.

### PHASE-03 (charter C, 2026-12-16)

Four commits: `abb74e2a` the departures renamed, `84158fd4` the check in `press-chrome`, `08338091` the filter, the setter, the
seats and `reveal-float`, `524d71b4` repairs. Gate 18809, lint 0; integration 1203. RV-215: eleven findings, six fixed, one
aligned, four tolerated. No test contradicted the design: every row of the keyboard table and every drag case held at the first
run of the green, but for a fixture that knew one seat's name only.

| pass | who | cost | outcome |
|---|---|---|---|
| the rename, the check, the stubs, the green | sub-orchestrator | | each smaller than a brief |
| red 1, tiers and ownership | pi `implement` | $0.12 | right, and twice too long |
| red 2, the keyboard | pi `implement` | $0.18 | the table exact; one list passed where windows were wanted |
| red 3, drags | pi `implement` | $0.16 | right; `drag-after` expected the first seat's op_end from any seat |
| red 4, press, restore, cases without code | pi `implement`, twice | $0.14, $0.08 | the first read whole files up to the context cap and wrote nothing; the second, told to read by ranges, was right. Written after the green, so its tests were never seen red; control 07 breaks the press |
| oracle per clause | pi `judgement` | $0.07 | seven weak spots, four worth a check |
| review of the diff | pi `judgement`, twice | $0.11, $0.05 | the first hit the context cap with no answer; the second, on events and seats alone, found the stale offer of a switch |
| the tests folded | pi `implement` | $0.19 | 949 lines to 697; it dropped two checks of the pad's flag, put back by hand, and left a temporary file |

Controls, 19, run twice (before and after the fold), each caught, restored and compared:

| broken | caught by |
|---|---|
| the filter in `context-layers` | `tiles-may-be-placed-where-the-floats-are-hidden`, its check of the layers only |
| the pinned cell out of `shown-cells` while hidden | `hidden-pins-are-still-planned` |
| no departures when hiding; when showing; when the value is unchanged | the preview test and row 14; the preview test and `reveal-float`'s contrast; that contrast |
| departures for the primary seat only | the preview test, row 14 and a pad's preview test |
| `press-chrome` without its check; asking for an owned window | `a-press-on-a-hidden-pins-title-does-nothing`; the two tests of a covered strip |
| `reveal-float` asking whether the window is in view; always writing; taking a tile too | `reveal-float-shows-the-floats-a-window-is-among` |
| `:pinned` writing the current context; `:floats` writing every context | nearly all; `hiding-a-contexts-floats-leaves-the-others` |
| `:pad` writing the flag without its setter; hiding the pad doing nothing | `the-pad-tier-is-the-pad-position` |
| the value stored as given | `the-setter-answers-the-value-stored` |
| PHASE-02's rules, now with hidden tiers: `:owned` ignored, `drag-target` over the whole plan, the zoom not asked | the drag tests of this phase as well as PHASE-02's |

For the phases that follow:

- `(tier-shown-p NAME &optional wm)` and its setter; the setter answers the value stored, NIL for a refusal, and runs the departures
  always. So PHASE-04's `hide-tier` must ask before it writes, if a hidden tier is to run none.
- `reveal-float` takes a window, answers T when the current context floats it, and writes only when the floats are hidden.
- `context-shown-layers` is not exported: `cell-layers` is its one caller.
- `t/tier-visibility.lisp`: `tier-wm` builds two seats, tiles a and b, floats, pins and a further context; `seat-keyboards` answers both
  keyboards. `drag-after` (any seat), `focuses`, `grabbed` and `moved-sent` are now in `t/fixtures/drags.lisp`.
- The tests named `with-pad-departures-…` keep their names: they are about pads, and SL-030's VT-3 looks for them.
- A running switch still offers a window whose tier was hidden after it began. Stepping onto it leaves the keyboard on the presented
  cell and a commit raises nothing (run by hand, and what a pad's window does today). RV-215 F-7.
- The recorded delta, `db6dfc39` to `524d71b4`, also holds `dedfb530` (CHR-028, integration split over processes), from
  another session. It adds lines to `orrery.asd` beside this phase's one; its other files are not this slice's.

For the checkpoint review, what I am least sure of, PHASE-01 to PHASE-03:

1. The switch above: a hide leaves a stale offer in the candidates, and the design speaks of the previewed window only.
2. Hide and show in one batch. The keyboard leaves a pin, since each write settles the seats; the pin's drag goes on, since drags
   settle once after `arrange`. Both follow the design's text, and no test covers the pair.
3. Two seats and a drag: the filtered history of `drag-live-p` is the primary seat's. A second seat's focus of a tile in the dragged
   tree ends nothing. Read, not tested beyond the pinned tile.
4. `settle-drags` asks about a zoom on the plans as `arrange` left them, hidden pins' plans among them but not their tiers. A pin zoomed
   while hidden is tested only through the hide, the grab and the show.
5. The stored plan of a context that is not current while its flag changes: only `build-saved-context` and the setter on a current
   context write it today. PHASE-05's carries may write it just after `enter-context`.
6. The demotion of PHASE-01 (a second pin or nameless pad joins the sequence with its floats shown) rests on synthetic files only.
7. `press-chrome` reads `held-windows` after the batch, so hide and show in one batch lets an old press through. Harmless by reading.

### Checkpoint, PHASE-01 to PHASE-03 (second seat, 2026-12-16)

Ledger RV-216. Codex `gpt-6.2-sol` (thread `01a27d39-f68b-71f2-9c4a-87c59879b158`) raised F-1 to F-3; two pi
`judgement` threads ran beside it ($0.16, $0.22). The one on events and seats found no wrong outcome, by reading. The one
on tests gave F-4 to F-6. Codex's first turn was cut off with nothing on the ledger and was resumed.

- **F-3, major, run by Codex and confirmed in the code.** A swap that goes on after the floats hide, or after a float takes
  or loses the focus, can drop on the wrong tile of two whose rings overlap: `drag-target` reads the grab's plan, whose history
  decides the overlap, and the last render used the history of now. The design names the grab's plan (section 3), and
  also says the target is found among what is drawn now. Escalated.
- F-1: the refusal of a window another overlay holds stays, hidden or not. The design names it.
- RV-215 F-7 has its final answer: IMP-172, not this slice.
- Codex's advice for PHASE-05, by reading: `send-to-overlay` shares the pad send's eligibility check, float lift and
  transfer, and the check stays before a pad is made. `pin` writes the flag after the transfer, so its departures are captured
  after the window has left its cell; a pad send captures before. Test a preview of the pinned window across a `pin`.

Repairs (a sub-orchestrator, no pi run and no Claude worker; each change was shorter than its brief). Controls ran in copies of the
tree outside the repository, so nothing here was broken and restored. All seven mutations of F-2, F-4, F-5 and F-6 passed the 18809
checks of the tests as they were, and none is equivalent. Each now fails, in one test:

| broken | caught by |
|---|---|
| F-2: `drag-finish` asks `cell-plan-current-p` too | `a-drop-in-the-batch-of-a-floats-zoom-acts-on-the-tiles-the-user-saw`; since F-3's repair, the test of the rings too |
| F-4: `tier-shown-p :pad` answers NIL | `the-pad-tier-is-the-pad-position` |
| F-5: a new context takes the current one's flag | `a-blank-context-the-sequence-opens-shows-its-floats`, rewritten |
| F-6 (a): `context-shown-layers` answers `(:tiled)` while hidden | `hiding-the-pins-draws-no-tile-of-their-context` |
| F-6 (b): `settle-drags` asks about `drawn-tiers` | `a-fullscreen-pin-over-a-fullscreen-tile-ends-a-resize` |
| F-6 (c): `display-as-rendered-p` compares layers, not cells | `a-swap-drag-released-after-a-summon-pad-…`, another pad shown |
| F-6 (d): `shown-layers` counts the current pad while hidden | the same test, the pad hidden |

F-3, fixed as the user ruled: `drag-target` and `swap-outlines` take the plan. The drop passes the cell's stored plan, the outline the plan
being drawn, which is the tiles layer of the same one. Only `replan` in `arrange` stores a plan, and a window's departure empties it, which
`same-tiles-p` refuses; so while the mailbox drains it is still the one last drawn. `fresh-plan` stays a check.

| broken | caught by |
|---|---|
| the target read in the grab's plan, for both | `a-swap-targets-the-tile-last-drawn-in-front-where-two-rings-overlap` and the pure `a-swap-targets-the-focused-of-two-overlapping-tiles-in-the-plan-it-is-given` |
| the same for the outline alone; for the drop alone | the first of these, in its outline or its drop checks |
| the drop reads `fresh-plan` | the first, its rows of the release batch |
| `drag-target` over the whole plan (PHASE-02's and PHASE-03's) | the two pure tests of a float over a tile, and two of `t/tier-visibility.lisp` |

Tests rewritten: the blank context's, and the summon's, which now runs over three displays. The callers of `drag-target` and
`swap-outlines` in `t/drag.lisp`, `t/chrome.lisp` and `t/drag-headless.lisp` pass a plan; their expectations are unchanged.

### PHASE-04 (charter D, 2026-12-16)

One source commit, `e2c057c0`. Gate 19008, lint 0; integration 1203. RV-217: six findings, one fixed, five tolerated, all nits.

| pass | who | cost | outcome |
|---|---|---|---|
| stubs, the green, the documents | sub-orchestrator | | smaller than a brief |
| red, all eight tests | pi `implement` | $0.10 | right first time |
| oracle per clause | pi `judgement` | $0.04 | no clause unmet; the weak spots are provenance, read by hand |
| review of the diff | pi `judgement` | $0.14 | no wrong behaviour; one wrong claim, on assertion messages |

Controls, 13, in copies of the tree, each caught:

| broken | caught by |
|---|---|
| `hide-tier` always calling the setter; `hide-pad` always writing the flag | `hiding-a-hidden-tier-runs-no-departures`, `hiding-a-pad-goes-through-hide-tier`; the second alone |
| `show-tier :pad` with no pad answering T | `showing-the-pad-tier-with-no-current-pad-is-refused` |
| the toggle reversed; a family command with another tier; `hide-tier` answering T | `the-tier-commands-show-hide-and-toggle-each-tier` |
| `hide-pad` hiding the pins | `hiding-a-pad-goes-through-hide-tier` and seven of the pad tests from before |
| the parser folding case; taking the keyword | `parse-tier-name-takes-the-three-names-and-nothing-else` |
| `*tier-names*` in another order; the pad always reported shown; the line's fields swapped; a boolean always true | `the-tiers-query-reports-the-three-flags`; the last also `a-boolean-line-field-reads-true-or-false` |

- VA-1: `bin/orrery` over a real socket and a running WM with no river printed the design's sample byte for byte, with the pins
  hidden through `orrery hide-tier pinned`. `docs/control-socket.md` has that output.
- The build in a copy of the tree, with no fasls of its own, was clean, so `pads` and `tiers` load in order.

For PHASE-05:

- `src/commands/tiers.lisp` holds the type `tier-name` and the commands; `pads` already depends on it, so `send-to-overlay` can go there.
- `hide-pad` is `(hide-tier :pad)`. From Lisp a command takes the keyword: `(show-tier :pinned)`. It always calls the setter, so it
  settles the seats also when the pins are shown.
- `start-pad-switch` (`t/fixtures/wm.lisp`) starts a switch that any departures end, while the pad is hidden: the probe for "wrote nothing".
- `docs/control-socket.md` describes the query and names the three commands; `docs/contexts.md` is still to do (EX-11).
- `line-field` now takes a `:boolean`.

## Autonomy log

One line per decision: phase, what, why, tier (decided / deferred / escalated).

- PHASE-01: one source commit and not two. The saver's test writes each changed fact and reads it back, so the comparison
  cannot be green before the format holds the flag. Decided.
- PHASE-01: the comparison and the silent event are rows in `context-scalar-changes` and `silent-changes`, not tests of
  their own, which would repeat them. VT-1, VT-2 and VT-3 in `plan.toml` name the rows. Decided.
- PHASE-01: a context of an unknown role that joins the sequence shows its floats too. The design names the second pin and
  the nameless pad; its reason, hidden as an overlay, holds for this one, and the path is the same. Decided.
- PHASE-01: `docs/session.md` gained the format 6 sentence, though the design's list of files omits it. Decided.
- PHASE-01: the previous-format test of the saver moved from 4 to 5; format 4 has no test of its own. Decided.
- PHASE-02: the green of each step written here, not by pi: each is smaller than its brief, and the tests came from pi. Decided.
- PHASE-02: three WM tests beyond VT-4: a pin zoomed without the focus, a float's drag under a zoomed float, and a tile's own
  zoom. EX-6 names each and no test covered it. A fourth shows `drag-live-in-p` passing the owned windows. Decided.
- PHASE-02: a fifth commit for the review's repairs. Decided.
- PHASE-03: `reveal-float` landed with the setter it calls, not before it as the sketch has it. Decided.
- PHASE-03: the tests named `with-pad-departures-…` keep their names (VA-1 allows it; SL-030's VT-3 finds them). Decided.
- PHASE-03: no Sonnet. pi transcribed the keyboard table and the drag cases exactly from a table in its brief. Decided.
- PHASE-03: red 4 was written after the green, its first run having produced nothing; its one rule has a control. Decided.
- PHASE-03: a pi run folded the new tests, and the controls ran again on the result. Decided.
- PHASE-03: the stale offer of a switch is tolerated, not a backlog item, until the checkpoint review has looked at it. Deferred.
- Checkpoint: RV-215 F-7 becomes IMP-172, against Codex's advice to fix it now: harmless, older than the slice, and no
  outcome in the design. Deferred.
- Checkpoint: RV-216 F-3 asks for a line of the locked design to change. Escalated.
- Checkpoint: RV-216 F-3 fixed: a swap's target is read in the stored plan, the one last drawn. Decided by the user (2026-12-16).
- Checkpoint: F-6 (a) gets a test and not a tolerance: a restart file can put a tile in the pinned context, and restore keeps it. Decided.
- PHASE-04: `line-field` gained `:boolean`, written `true` or `false` as the JSON has it. The design gives the query's line a boolean
  field and no line had one. Decided.
- PHASE-04: `docs/architecture.md`'s table of files gained `tiers.lisp`, and `pads.lisp`, which it lacked. Decided.
- PHASE-04: `hide-tier`'s quiet second call is tested by a switch that any departures end, with the setter beside it as the contrast, and
  not by counting calls, which would test shape (STD-002). Decided.
- Checkpoint: the blank-context test no longer closes a context first. That part asserted nothing about the flag; VA-2 covers closing. Decided.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-16 · PHASE-04 completed · the commit that carries this

### Produced
- SL-035 — design drafted and repaired four times; ordered after SL-034.
- DEC-315, DEC-317 to DEC-322 — the inquiry's answers, all accepted.
- RV-206 — the design review, 19 findings, all verified, concluded.
- CHR-027, CHR-028 — each gained a task, from the user's remark on WM tests.
- RV-211 — PHASE-01's review, nine findings, concluded.
- RV-212 — PHASE-02's review, eight findings, concluded.
- RV-215 — PHASE-03's review, eleven findings, concluded.
- RV-216 — the checkpoint review, six findings, concluded.
- RV-217 — PHASE-04's review, six findings, concluded.
- RV-209, RV-210 — the plan reviews, 20 findings, all verified.
- IMP-155 — started; this slice completes it. IMP-019 — gained a third trigger.

### Learned
- DEC-321, RV-206 F-1 — a tile drag depends on the focus history, floats included.

### Open
- CHR-042 — migrate the live restart file before reloading.
- Next: charter E, PHASE-05.
