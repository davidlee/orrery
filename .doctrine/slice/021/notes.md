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
