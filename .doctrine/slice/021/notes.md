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
fresh-as-of: 2026-12-08 · design locked (stage plan) · ec3e0bcf

### Produced

- DEC-224, DEC-225 (amended: seed 20260101), ASM-005; RV-095 (concluded);
  design.md (run dr-01a25550…, locked rev 54).

### Learned

- Lock gate refuses severe findings verified without a route; fix is
  reopen → dispose `--route` → verify → re-conclude. Set `--route` on the
  first dispose.
- research.md Thread 1's first reproduction was wrong (seed/rings); design
  cites seed 2 trial 919 (`research/raw/probe-sl021-review.lisp`).

### Open

- ASM-005 held: validated by pure test 2 / `*dropped-bar-tree*` exemplar.
- Reconcile: SL-005 design § "What is under a bar gives way" rewording
  (design § Code impact).
- Audit: re-run `research/raw/probe-sl021-sweep.lisp` and
  `probe-sl021-holes.lisp` against landed code (design § Verification).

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
