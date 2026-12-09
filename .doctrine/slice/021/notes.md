# Notes SL-021: Nested tab bars give way without overlap; chrome property seed-independent

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design review passes (2026-12-08)

- Pass 1, informal (pi, adversarial): overview and rule. Counterexample
  numbers corrected (seed 2, trial 919); seam-test redundancy and the
  `0 ≤ drop ≤ O` bound stated; a coordinate-frame objection was rejected with
  evidence and conceded.
- Pass 2, RV-095 (pi, adversarial): all five sections. F-1…F-7, all fix-now.
- **No further pass needed.** The rule has had two hostile passes and the
  remaining sections one; the last round's findings concerned evidence
  recipes, not the design. What another pass would probe, if wanted: whether
  the two exemplars stay on their shapes after `barred-plan`'s move (each
  asserts its shape, so a drift fails by name), and the reconcile wording for
  SL-005. Neither needs a pass before locking.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-09 · close · 7b4e711f

### Produced

- DEC-224, DEC-225 (seed 20260101), ASM-005; RV-095 and RV-100;
  design.md (run dr-01a25550…, revision 60).
- PHASE-01 `8e67205f`, PHASE-02 `b6d4cca0`; RV-103; C-02 realisation variance.
- RV-103 F-3 records the placed-bar wording in SL-005. ISS-024 is the
  originating overlap and reach issue.

### Learned

- Lock gate refuses severe findings verified without a route; fix is
  reopen → dispose `--route` → verify → re-conclude. Set `--route` on the
  first dispose.
- research.md Thread 1's first reproduction was wrong (seed/rings); design
  cites seed 2 trial 919 (`research/raw/probe-sl021-review.lisp`).
- RV-103 F-1 records why import-commit boundaries matter when other work lands
  between phases. RV-103 F-2 records the difference between the caller's
  arguments and the predicate's arguments.

### Open

- CHR-027 tracks the unit suite's wall-time budget. RV-103 records the
  comparison with the PHASE-02 baseline.
- IMP-116 owns per-child bars and their give-way geometry.

## Bar-model dependency (2026-12-09; superseded within the hour)

**First statement of the ordering was wrong — corrected, not amended.** The user
first agreed the bar unit (IDE-021 v1 / IMP-116) should run before this slice,
then reversed it after a second opinion: **this slice lands first**, and the bar
prototype follows. Nothing was built against the first statement, so the cost is
this paragraph.

Consequence for this slice: none. The design and its verification basis stand as
locked, and the ordering is the one its own § Code impact assumed (it rewrites
`giving-way-edge`, `bar-seam` and `ring-strips` against today's one-bar-per-
container model).

Consequence for the bar unit, which is the reason for recording it here: it now
inherits a landing rather than feeding one. When it lands, the band model must be
reconciled against this design rather than beside it — `bar-lower-edge`'s inputs
(a placed bar's painted box, and the *band's* rect top in place of a reserve), and
"whose container holds ITEM" (a band keeps its owner, so a child band must be
bound to its own child's tile and subtree, or "holds it" starts admitting items
outside the band's layout). This slice's overlap oracle and its DEC-225 exemplars
are the baseline the prototype measures itself against; do not re-baseline
`research/` for it (the probes reach `chrome.lisp`, which the bar unit changes
only afterwards).

## The overlap oracle moves into the fixtures (2026-12-10; design amendment)

**What forced it.** The design's Test 1 asserts "no fill overlap", but the only
oracle that can say so — `fill-overlap-defect` with `rects-intersect-p` — lived in
`t/properties.lisp`, which the system loads *after* `t/chrome.lisp`
(`orrery.asd:143` vs `:148`). FiveAM compiles a test body when its file loads, so
a call from a pure test is an undefined-function warning at compile: `just test`
green, `just lint` at one warning, POL-001 broken at a boundary that reads green.
Found by plan review RV-099 F-1; the user answered **A** (move the oracle) rather
than reading the design's promise down, and kept the row-28 assertion as well —
it pins the original defect as geometry while the oracle checks every rendered
fill of the exemplar.

**The split was half-made already**: `fill-overlap-defect` calls `screen-fill-rects`
and `visible-chrome`, both fixtures. So `rects-intersect-p` and
`fill-overlap-defect` move beside them, `t/properties.lisp` keeps the property and
its counters, and nothing duplicates (STD-003).

**Engine ordering, learned the hard way** (see the memory recorded with this
note): a locked design cannot be amended by editing `design.md` and calling
`design adopt` — adopt refuses against a locked run, and `design apply` refuses
once the document diverges from the run's watermark. The lawful sequence is:
revert `design.md` → `design apply` a `stage` regression to `reviewing` → re-apply
the edits → `design adopt --expect <fingerprint>` → `declare` one `att-` per
reviewed section → `checkpoint_act review-disposed` naming the pass →
`checkpoint_act design-accepted` → `stage` to `locked`. Ten acts for one row, but
each records a real fact: the content moved, and the coverage moved with it.

**Plan and ledger consequences.** PHASE-01 gains `EX-8` (both names in the
fixtures, neither left in `t/properties.lisp`) and `VT-2` proves it; `EX-6`/`VA-3`
widen to `t/properties.lisp`; the ledger gains C-22 and re-extracts C-12/C-14
after the amendment (quotes are verbatim, so a design edit is a re-extraction, not
an edit of the quote). Plan review RV-099's other three findings — VT-1's keywords
pre-existing so EX-2 was unprovable, the `*property-seed*` docstring turning false,
and a lone `gated_by` — are fixed in the same revision.

**ASM-005 is a preservation invariant, not a second reproducer** (found in
PHASE-01 execution, from a worker STOP). The exemplar cannot distinguish the two
rules by gaps: at the old cut of 27 the top strip's outer band keeps its row 1
(screen 27) and the inner ring run at strip row 2 (screen 28) is never clipped
(it is not an outer band), so rows 5..28 in a column through the bars are
painted at either cut. What differs is that under the old rule row 27 is painted
twice — `(:bar 2)`'s box `(5 27 990 1)` and the strip's outer run. **The defect
this slice fixes is overlap; the hole probe is a preservation check.** The design
already says so (`design.md:255`, "old rule: cut to 27, b's top strip overlaps
(:bar 2)"; `:263`, "ASM-005's pinned example"), so test 2 is a pin — green before
and after, and failing the phase if it ever goes red. The phase sheet's red-first
clause claimed otherwise and was corrected during execution: writing "TDD red
first" over an invariant that both rules satisfy is the mistake to avoid, not a
defect in the design.

## PHASE-01 executed

**Landed.** `giving-way-edge (item top bars)` replaces the seam-band test, byte
for byte as `design.md:106-123` writes it; `bar-seam` deleted; both call sites
keep the design's arguments (`bar-drop`: reserve top + before, every bar placed
so far; `ring-strips`: border box top, the whole `bars` list); `bar-box`
untouched, so a drop moves a bar's top and never its lower edge. `barred-plan`,
the two exemplars, `give-way-exemplar-plans` and the overlap oracle
(`rects-intersect-p`, `fill-overlap-defect`) now live in `t/fixtures/plans.lisp`,
appended after `screen-fill-rects`/`visible-chrome` so no forward reference
warns under POL-001. Two pure tests state the rule.

**Evidence.** `just gate`: **9604 checks, 9604 pass, `lint: 0 warnings`**
(baseline 9597, +7: 6 checks in test 1, 1 in test 2). `just perturb`: `all:
pass`. Red first: test 1 failed 3 of 6 pre-change — the cut picture, the strip
against `(:bar 2)`'s box, and `fill-overlap-defect` returning
`((:ring b :top) (5 27 990 1) (:bar 2) (5 27 2 1))`.

**Two independent passes, both clearing it.** The oracle verified EX-1..EX-10
and VA-1..VA-7, each with its own command, and hand-derived the exemplar
geometry from the code rather than the test — arriving at the same boxes, edges
and cut. VA-6: `rg -n bar-seam src` prints nothing; the term is gone from the
repo. VA-7: the only removals from `t/chrome.lisp` are moved `barred-plan`, the
old section comment and the ISS-006 test's tree literal; no assertion was
removed or altered. The design-fidelity reviewer, with no shell, met every
clause of § The rule and found neither test green for the wrong reason: the
numbers are derivable from `barred-style` alone, not copied from output.

**RV-101** (implementation, `SL-021@PHASE-01`) records the four findings and
their dispositions. Two matter beyond the phase:

- **PHASE-01/EX-2's second clause is false of `bar-drop`.** It reads "`bar-drop`
  and `ring-strips` no longer take a style argument". `ring-strips` does not;
  `bar-drop` still does and must, because it needs `(gap-share style)` for `top`
  and has no plan in scope. The design only claims they stop *passing* it, and
  that holds. Disposed **follow-up, routed to review**: `/reconcile` corrects
  the criterion text with a variance. Do not read a literal EX-2 as a failure of
  a correct tree.
- **The reworded section comment headed only the pre-existing tests**, though it
  now names the new rule. Moved above the two new tests.

**Carried for audit.** `bar-box`'s docstring still says "reaching the outer band
below its seam" (`src/model/chrome.lisp:189`). EX-5 enumerates five prose sites
and `bar-box` is deliberately not among them — its body must not move — so this
is in scope by the letter and stale by the spirit. Candidate cleanup, not a
criterion failure. Also: test 2 pins ASM-005 but cannot catch an *over*-cut (a
cut past 28 stays green); the exact cut is test 1's picture, which is where the
design puts it.

**Second opinion unspent.** `quotient` is not on this jail's PATH, so the GPT
run the orchestration budgets for PHASE-01's rule and geometry had no leash. The
packet is `/tmp/sl021-phase01-packet.md` (diff, then § The rule and § Tests
verbatim). Nothing was substituted for it; the budget stands at 2 runs for
PHASE-02's reach guards if needed.

## PHASE-02 executed

**Landed.** `chrome-fills-do-not-overlap`'s per-plan body is one local function
`check (plan focused label)` inside a `labels`, over the four reach counters the
surrounding `let` declares: chrome, defect, one `is`, and the four `incf`s.
`check` is called first for both plans from `give-way-exemplar-plans`, then for
every random trial. The focused window is a parameter because the trials pass
`(first history)` while the exemplars' history is `'(b)`. Each exemplar also
asserts the shape it is there for, naming its tree symbol. `*property-seed*` is
back to 20260101 and its docstring no longer claims the chrome-fill reach hangs
on rare trials: the give-way shapes come from the exemplars, so the seed does not
govern reach. No generator, no `gen-chrome-style`, no `sliver-weight`, no
`*property-trials*`, and no line inside the four reach helpers changed — the
exemplars supply reach, not a weakened predicate.

**Red first, seed alone (20260101), before the exemplars.** Exactly the one
failure the sheet predicted, and no other:

```
Running test CHROME-FILLS-DO-NOT-OVERLAP ...f..
 Did 6 checks.
    Pass: 5 (83%)
    Skip: 0 ( 0%)
    Fail: 1 (16%)

 Failure Details:
 --------------------------------
 CHROME-FILLS-DO-NOT-OVERLAP in PROPERTIES []:
      no trial had a window top inside a bar's outer band
 --------------------------------
```

**Green at the same seed, after the exemplars.** The green comes from the
counters turning positive, not from a guard having moved:

```
Running test CHROME-FILLS-DO-NOT-OVERLAP .......
 Did 10 checks.
    Pass: 10 (100%)
    Skip: 0 ( 0%)
    Fail: 0 ( 0%)
```

10 rather than 6, and it is accounted for: the exemplars are checked *outside*
the `for-all`, whose per-trial results FiveAM discards, so the two exemplar calls
to `check` contribute their overlap `is` twice (+2) and the two shape assertions
are new (+2). Nothing else in the suite's count moved except by this.

**The property at nine seeds** — every seed 10/10, i.e. 6/6 of the old checks
plus the four the exemplars add:

| seed | result |
|---|---|
| 20260101 | Did 10 checks. Pass: 10 (100%) |
| 20260102 | Did 10 checks. Pass: 10 (100%) |
| 1 | Did 10 checks. Pass: 10 (100%) |
| 2 | Did 10 checks. Pass: 10 (100%) |
| 3 | Did 10 checks. Pass: 10 (100%) |
| 4 | Did 10 checks. Pass: 10 (100%) |
| 5 | Did 10 checks. Pass: 10 (100%) |
| 6 | Did 10 checks. Pass: 10 (100%) |
| 7 | Did 10 checks. Pass: 10 (100%) |

**Gate, perturbation, budget.**

```
Did 9608 checks.
   Pass: 9608 (100%)
   Skip: 0 ( 0%)
   Fail: 0 ( 0%)

unit: 5.1 s, over its 5 s budget
lint: 0 warnings
```

`just perturb`: `all: pass`. `just test`'s reported unit time: `5.1 s`, `5.1 s`,
`5.2 s`, `5.2 s`, `5.3 s` across five runs including the worker's — a 0.2 s band
around the reported 5.1 s baseline, which is timing noise on a suite already
reporting over its 5 s budget. VA-2's operative clause is *no trials added*
(CHR-027), which `git diff` proves; the wall clock does not move beyond the band
and is not the criterion. Gate total 9604 → 9608 is the property's four extra
checks and nothing else.

**Beyond the suite: the two probes, against this tip.**

`probe-sl021-holes.lisp`, 1000 trials per seed, verbatim:

```
seed 20260101  overlaps 0 trials-with-new-holes 0 with-pre-existing 0 cuts 24 cut-above-chosen-bar-top 1
seed 20260102  overlaps 0 trials-with-new-holes 0 with-pre-existing 0 cuts 31 cut-above-chosen-bar-top 0
seed 1         overlaps 0 trials-with-new-holes 0 with-pre-existing 0 cuts 32 cut-above-chosen-bar-top 2
seed 2         overlaps 0 trials-with-new-holes 0 with-pre-existing 0 cuts 25 cut-above-chosen-bar-top 1
seed 3         overlaps 0 trials-with-new-holes 0 with-pre-existing 0 cuts 19 cut-above-chosen-bar-top 0
seed 4         overlaps 0 trials-with-new-holes 0 with-pre-existing 0 cuts 27 cut-above-chosen-bar-top 0
seed 5         overlaps 0 trials-with-new-holes 0 with-pre-existing 0 cuts 40 cut-above-chosen-bar-top 0
seed 6         overlaps 0 trials-with-new-holes 0 with-pre-existing 0 cuts 26 cut-above-chosen-bar-top 0
seed 7         overlaps 0 trials-with-new-holes 0 with-pre-existing 0 cuts 29 cut-above-chosen-bar-top 0
seed 99        overlaps 0 trials-with-new-holes 0 with-pre-existing 0 cuts 31 cut-above-chosen-bar-top 0
```

`probe-sl021-sweep.lisp`, verbatim:

```
== 300 trials ==
seed 20260101  defects 0 reach (bars seam band dropped) (53 44 0 1)
seed 20260102  defects 0 reach (bars seam band dropped) (51 48 1 1)
seed 1         defects 0 reach (bars seam band dropped) (47 41 0 1)
seed 2         defects 0 reach (bars seam band dropped) (55 51 0 0)
seed 3         defects 0 reach (bars seam band dropped) (39 34 0 1)
seed 4         defects 0 reach (bars seam band dropped) (52 47 2 1)
seed 5         defects 0 reach (bars seam band dropped) (50 41 0 1)
seed 6         defects 0 reach (bars seam band dropped) (45 37 1 1)
seed 7         defects 0 reach (bars seam band dropped) (39 34 0 1)
seed 99        defects 0 reach (bars seam band dropped) (47 43 0 3)

== 1000 trials ==
seed 20260101  defects 0 reach (bars seam band dropped) (155 133 1 5)
seed 20260102  defects 0 reach (bars seam band dropped) (150 134 1 2)
seed 1         defects 0 reach (bars seam band dropped) (137 120 3 4)
seed 2         defects 0 reach (bars seam band dropped) (155 142 2 5)
seed 3         defects 0 reach (bars seam band dropped) (144 123 0 3)
seed 4         defects 0 reach (bars seam band dropped) (173 146 2 4)
seed 5         defects 0 reach (bars seam band dropped) (142 122 3 7)
seed 6         defects 0 reach (bars seam band dropped) (153 129 3 4)
seed 7         defects 0 reach (bars seam band dropped) (164 149 0 5)
seed 99        defects 0 reach (bars seam band dropped) (165 150 2 6)
```

0 overlaps and 0 unpainted rows at every seed and both trial counts; the band
reach is 0 at 300 trials on seeds 20260101, 1, 2, 3, 5 and 7, which is exactly
the shape the sliver exemplar now supplies to the suite. The reach counts are not
asserted (C-19).

**Diff.** `jj diff --stat t/properties.lisp`: 1 file changed, 39 insertions,
25 deletions; no hunk touches `some-bar-dropped-p`, `window-top-under-bar-p`,
`top-on-seam-p` or `top-inside-band-p`. `src/` is untouched.

**Post-review repair (RV-102 F-1, F-5).** The four counters counted plans from
two sources while being named `trials-with-*` and failing with "no trial …". Both
the oracle and the reviewer called that a false witness, so rather than reword the
messages the counters were renamed `plans-with-bars`, `-giving-way`,
`-top-inside-band`, `-dropped-bar` and the guards now read "no plan …"; a comment
at the exemplar block says what the counters sum over and why. The name was the
root of the misreading, the messages were its symptom. This is a rename inside one
test body, not a change of reach, oracle or trials.

**Independent passes on this phase.** An oracle (bash, read-only) re-derived every
criterion mechanically, re-ran the nine-seed property and both probes, and diffed
the `seed …` lines recorded above against its own fresh runs: byte-identical, 10
and 20 lines, so the evidence in this file is measured, not restated. It also
demonstrated the decisive claim rather than assuming it — rebinding
`give-way-exemplar-plans` in memory to return bar-free plans made seed 20260101
fail again with the same message recorded above, while 20260102 stayed green
without the exemplars. That is DEC-225's whole argument, shown both ways.
A reviewer with no shell checked the diff clause by clause against § The property
and found no unmet clause. Its three witness-strength notes are RV-102 F-2, F-3
and F-4; none is a hole in the rule, and each is discharged below.

**Carried to audit (RV-102).**

- **The guards no longer witness generator reach** (F-2). Summing over exemplars and
trials is what C-13 mandates, so a generator regression that emptied the random
stream of a shape would leave the guards green; the sweep probe still reports that
reach per seed, and C-19 says it is not asserted. The property now proves exemplar
reach. Worth one line in the audit's own reasoning, not a defect.
- **`plans-with-giving-way`'s exemplar share is arithmetic coincidence** (F-3). The
dropped-bar exemplar asserts `some-bar-dropped-p`, which does not imply a top on a
seam; it supplies the counter only because the inner seam `20 + 1 + 5 = 26` lands
exactly on `b`'s border-box top 26 under `barred-style`. The design names exactly
two exemplar assertions, so a third is outside its letter. If the drop rule or
`barred-style`'s inner gap changes, the guard goes red naming the seam — loud, but
not silently attributed to an exemplar.
- **An exemplar overlap check is vacuously satisfiable** (F-4). Absence of a defect
cannot distinguish "no two fills share a pixel" from "nothing painted". Partly
covered by `plans-with-bars` requiring a `:bar` item in the chrome, and by
PHASE-01's pure tests, which assert the exact ring strips and the cut of these same
two plans. Inherent to a no-overlap oracle; predates this phase.
- **Span shift.** The seed docstring gained a line, so every `t/properties.lisp`
span recorded before the repair is one short: `some-bar-dropped-p` is 1030-1044,
`window-top-under-bar-p` 1046-1068, `top-on-seam-p` 1070-1073,
`top-inside-band-p` 1075-1078, the property 1079-1135. The phase sheet is
corrected to match.

**The SL-005 reconcile obligation.** At reconcile, SL-005's § "What is under a
bar gives way" (`.doctrine/slice/005/design.md:597`) is rewritten around *placed
bars* rather than a seam: a bar's lower edge is the row below its placed box, and
a descendant gives way when a bar holding it reaches below its first row, taking
the lowest such edge (DEC-224, ISS-006). Nested and dropped bars are named in the
rewritten paragraph, and the bars above fill the rows the giving-way bar leaves
(ASM-005). The seam survives twice only: as prose that locates DEC-040's
inner-ring separator, and as the test-side term the overlap property's reach
helpers use — it is no longer part of the rule. Everything from "With a zero-width
inner ring" onward is unchanged.

## Audit (RV-103)

Both audit probes ran on the current source with the two code imports
present. The ten 1000-trial seeds produced zero overlaps and zero uncovered
rows. All 30 per-seed output lines, including the 300-trial sweep, matched
the phase evidence. The audit gate passed with zero lint warnings. The
default perturbation passed with 9608 unit and 1072 integration checks in a
private `XDG_RUNTIME_DIR`; the inherited runtime directory was read-only in
the sandbox. Perturbed timing was 5.5 s for unit and 82.6 s for integration,
both beyond the printed budgets. The property adds no random trials.
The unperturbed gate measured 5.4 s. Isolating the PHASE-02 change by
reloading PHASE-01's property file and committed seed gave 5.4 s and 5.5 s
in alternation with the current property, also 5.4 s and 5.5 s.

The Quotient form probe used `read` (2 requests, $0.00077). The phase-range
pass used `judgement` (4 requests, $0.00949) and stopped at its context cap.
Its continuation (2 requests, $0.01088) confirmed the recorded ranges and
lifecycle divergence. The harness lacked the host's jj executable, so the
auditor verified both import patches locally. The remaining GPT review run
was left unspent. DEC-225 deliberately aggregates exemplar and random
reach, and the two sources of evidence are already distinguishable.

## Closure

RV-103 records the SL-005 paragraph edit. The close gate passed 9608 unit
checks with zero lint warnings. The unit suite reported 5.5 s against its
5 s budget, tracked by CHR-027. Both phases and all four declared paths
were accounted for. ISS-024 records the fix and RV-103 evidence.
