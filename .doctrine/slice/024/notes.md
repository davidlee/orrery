# SL-024 notes

## Where the evidence lives

The research round is with the card it serves: `.doctrine/backlog/idea/021/notes.md`
holds the river and `src/` reading (2026-12-08), the four sketch probes, the four
amendments binding on the design, and the v0 prototype's log. The four premises
the design loads from earlier rounds, cited rather than re-derived:

- DEC-224 — an item gives way to the lowest lower edge among placed bars that
  hold it and reach past its first painted row (SL-021).
- `box-minus` / `cut-box` with DEC-229 — a tile's shadow is cut by every placed
  bar (SL-023).
- The 2026-12-04 rendering prototype on IDE-001: the plan must publish container
  geometry; chrome lifecycle needs a stable container id; River can report an
  interaction with chrome.
- `t/fixtures/pointer.lisp` — the virtual pointer that already injects a button
  against headless River, proven by `virtual-pointer-reaches-the-wm`
  (`t/pointer-headless.lisp:46`). The strip witness reuses it rather than
  inventing an injection route.

## What the review settled

RV-105, four passes, ten findings: eight verified, F-1 and F-9 withdrawn.

The two withdrawn findings are the instructive pair. F-1 aimed at a revision
that no longer existed (the style-colour request landed while the pass was
reading). F-9 asserted that the headless harness cannot originate a
`shell_surface_interaction`; it can, because the harness injects a button and
River does the hit test and the emit. The raiser's error there was search
scope — `t/chrome-headless.lisp` and `vendor/` were grepped for pointer
machinery, `t/fixtures/pointer.lisp` was not. Before claiming a capability is
absent, grep the whole test tree for the fixture that provides it.

The findings that survived changed the design in ways worth remembering: the
press is one automated case (not a case plus a demonstration); River's
interaction slot is latched and last-wins, so the WM records the latest named
surface per seat and no layer of ours is a queue; the overlap oracle takes an
oracle-local rule set so accordion does not widen four other suites; the strip's
committed region is checked against its placed box before the press, so a failed
witness separates region from routing.

## Further review passes

A fifth pass was not run, and none is needed before implementation, for this
reason: every finding on RV-105 is terminal, every concrete reference in the
design resolves in the tree (28 backticked names checked mechanically), and what
remains uncertain is not a design question but an execution one. Each of the
following is already a criterion in the plan rather than an open premise, so a
further prose pass would re-read the design without new evidence:

1. Whether an injected press actually reaches a shell surface's committed region
   on this River build. Written as the Headless River case, not yet run.
2. Give-way at a flush edge and at rounded corners, where a bar's lower edge
   touches an item's first painted row. Pinned as the touching case in DEC-233's
   terms; unexercised until the fill oracle sees accordion.
3. Three-state colour resolution for non-tab bars, including a folded strip
   being inactive and a maximised title being the active window's.
4. The compact-height clamp, particularly accordion inside accordion, where the
   fallback drops bars rather than painting half-strips.
5. Two strip events inside one manage sequence, and a touch event that carries no
   pointer position or button.

If implementation falsifies one of these, the answer is a design revision on
that point, not a broader pass: each is bounded by a decision already accepted.

## Plan authored (design locked at r70)

Six phases, 37 exit criteria, 23 verification rows, 3 process gates, 28 proof
rows, and a commitment ledger of 51 rows whose 51 quotes are verbatim slices of
the design. Coverage is clean in both directions: every exit meets a
commitment, every exit is proved, and only the three process gates prove
nothing (deliberate, recorded in plan.md).

Two independent plan reviews ran on fresh contexts, each on its own ledger
(RV-107 commitments, RV-108 sequencing), raiser labelled for its viewpoint. All
24 findings were verified; two were answered without change (a VA row cannot sit
in `satisfied_by`, which maps exits only; PHASE-06 stays one unit with a named
checkpoint). What they caught, in order of consequence:

- **PHASE-01 would have ended red.** Retiring `container-entry-reserve` there
  breaks `chrome.lisp:203,217,238` and four shipped assertions, while
  PHASE-02/EN-2 claimed those suites green. The reserve now survives PHASE-01
  with an equality requirement, and PHASE-02/EX-6 retires it.
- **The overlap oracle would have lost four rules.** "accordion only" in the
  local `:rules` set replaces the baseline for every container, silently
  dropping `share-h`, `share-v`, `master-stack` and `overlay` from
  `chrome-fills-do-not-overlap`. EX-8 now says baseline plus accordion.
- **A maximised title's face was asserted a phase early** (PHASE-04/EX-4,
  PHASE-04/VT-3), before PHASE-05 carves any maximised title.
- **`shared tabs use the tab pairs`** had no commitment row and no criterion, so
  a shared tab could have painted from `:bar-*` and passed everything. C-51 and
  PHASE-04/EX-3 close it.
- **Three keyword floors were already satisfied** by existing text, so
  `verify-vt` would have passed with no new test; all three now name their own
  new symbol.

Lifecycle note: `slice status` moved `proposed → plan [skip]` because the design
lock lives in the design run state rather than a lifecycle transition. The lock
is real (revision 70, gate cleared, RV-105 and RV-106 concluded); only the
transition was skipped.

## PHASE-01 — bars in the model (completed)

What landed. A placement may carry a bar request: `title-request height` or
`folded-request`. Evaluation carves a title's top reserve from the child's
rounded tile before the leaf step and before a nested rule runs, rounding the
shared edge once; a folded strip publishes the whole tile and visits the subtree
invisible with zero-height content, keeping the entries the plan and the focus
history need. The plan publishes one flat `plan-bars` list: a container's shared
tab bar, its children's bars in child order, then the bars inside nested
containers. A bar record carries kind, subject, the subject's rounded tile, the
reserve removed from it, and whether the subject is its parent's active child.
`tabbed` is untouched and its published reserve is `equal` to its container
entry's. Chrome is untouched; `container-entry-reserve` still exists.

**The first pass was wrong in three ways, and the sheet caused two of them.**
The sheet's assumptions narrowed the design without a decision: it said a
container never requests a bar, and that `bar-bounds` is the reserve. An
independent oracle found both, plus a depth-first bar order where EX-5 asks for
breadth-within-a-container. All three were repaired with tests that fail on the
first pass's code. Lesson for the remaining sheets: expand the design's own
words, do not restate them in narrower ones. The correction is recorded in the
phase sheet under "Correction after the first verification round".

Verification. `just gate`: 12080 checks, 0 failures, `lint: 0 warnings`, run by
the seat after every repair. An oracle then re-checked EX-1..EX-6 on the repaired
tree by evaluating trees directly, not by trusting the suite, and an adversarial
review read the diff against design sec-02: no blocker, no major left, seven
minors and five nits, all dispositioned on RV-109 (15 findings, all verified).

Two follow-ups the phases ahead must honour:

- **Bars are not moved by the camera.** `moved-plan` translates tiles and
  container entries only; PHASE-05/EX-1 owns bar translation, and it lands after
  PHASE-02 switches chrome onto `plan-bars`. PHASE-02 must therefore not build a
  chrome picture from a shown plan with a non-origin camera: on a `run-h` strip
  the bars would be ruled in canvas coordinates.
- **A config rule cannot ask for a bar yet.** The request constructors are
  exported from `ORRERY.MODEL` only, not the `ORRERY` facade. PHASE-03, which
  exercises a rule defined outside the built-ins, is where the facade catches up.

Also deferred to PHASE-05/EX-1: a `bar-with` copier, so the translation has one
place to build records. Tolerated: `valid-request-p` accepts a non-finite height,
reachable only through the internal constructor.

**A second review round, external and in a fresh context, narrowed nothing and
pinned one picture.** A strong outside reader checked the land against design
sec-02 clause by clause and against the suite. It read the three readings the
repairs had adopted as correct, and added the case the suite was missing: a
container carrying both the title its placement requests and the shared tab bar
of a home rule. Its bars are `(:title subject (10 20 120 60) (10 20 120 6) t)`
then `(:tab subject (10 26 120 54) (10 26 120 20) t)`, so a nested tab bar's
bounds are the carved remainder and cannot encroach on its parent's title. No
blocker, no major; three minors and four nits, all answered.

Four fixes landed, none touching a decision:

- **A folded strip's child is visited invisible explicitly, leaf as much as
  container.** `strip-request-p` and `content-visible-p` are now one rule for
  both branches; before, the container said it outright and the leaf left it to
  `leaf-placement` hiding a zero-height rect. No plan output can witness the
  difference, since a zero-area rect is hidden either way. The point is the next
  phase: an ordinary title's test reads `visible-p` before the leaf step, and a
  folded leaf now reaches it `nil`, as the design's clause says.
- **`folded-request` states the contract the code always had.** A placement's
  `visible-p` says whether its slot is shown at all; a strip hides the child's
  own content, not the slot. So place the child visible: a strip on an unshown
  slot publishes nothing, silently. Pinned by a test, so a PHASE-03 accordion
  author cannot lose every strip to a `nil`.
- **The titled-container picture is pinned** (above), with `container-entry-of`
  as the one name for "the entry for this container".
- **`bar-bounds` is documented as one concept:** the rect its reserve was cut
  from, whether that rect is the subject's rounded tile or the remainder a title
  left of it.

Carry-forwards the later phases have to decide, not inherit by accident:

- **The selection outline would now exclude a container's own title.**
  `selection-outline` (`src/model/chrome.lisp:591`) draws inside
  `container-entry-rect`, which for a titled container is the carved remainder
  (`(10 26 120 54)`), not the tile. No shipped rule requests a bar, so nothing
  is affected today; PHASE-02 must settle it on purpose, with its outline test,
  rather than discover it.
- **A folded leaf's hidden rect can lie outside its own tile when a gap is set.**
  With `:inner-gap 8` the leaves of a folded `share-v` land at `(14 84 112 0)`
  where the tile ends at row 80. That is `leaf-placement`'s existing behaviour
  for a zero-height rect, not a bar defect, and no consumer was checked for
  reading it. Look again when PHASE-05 draws strips; a backlog item if a
  consumer appears.

## PHASE-03 — accordion, the layout-param trait and the fallbacks

The built-in `accordion` ships (v0's prototype retires at PHASE-06): one bar per
child in vertical tree order, preceding siblings folded above the open child,
following below, exact common edges, evaluation doing the rounding.

The phase carried the design's one general extension point, not just a rule. An
opt-in `:style-params` trait names a function of the effective style, and
`rule-placements` merges what it returns *under* the container's stored params
before the four-argument call. Two consequences worth keeping:

- **A style default is never written back.** The merge is call-local, so a save
  round trip still stores exactly what the user set. Pinned with a rule defined
  outside the builtins, which is also the witness that the trait is general: the
  test rule receives `:probe-bar`/`:probe-gap` from the style, keeps its own
  `:probe-bar 7`, and its container still reads `(:probe-bar 7)` afterwards.
- **A keyword-valued param is not mistaken for a key.** `params-over` walks the
  defaults pairwise rather than by `getf`, so `(:fold :hide)` merged over a
  style default cannot consume the following key as a value.

Geometry decisions:

- `:open-min` is `insets + 1` and `:strip-min` is the same number: the smallest
  strip whose box still paints after both of the gap's shares are taken. Both
  caps of the design's formula are applied — v0's `floor(height / (children +
  1))`, then `floor((height - :open-min) / children)` — so the open child's
  client row is protected before the paint test, and the design's worked check
  (100 pixels, ten children, 14 pixels of insets → 8) comes out at 8, below the
  15 a strip needs, so the fallback applies.
- A fallback places the hidden children at the whole tile. Nothing reads those
  rects while they are hidden; a focus change re-places from the tree.
- A fold boundary answers the container from `accordion-move-edge`, so the edge
  is a no-op. Answering nil would hand the boundary to an enclosing `share-v`,
  which would trade weights on an edge the accordion owns.
- `accordion` is **not** transparent. v0's traits said `:transparent-p t`, which
  loses the rule when a second child arrives; keeping the container is what
  makes the rule survive, and the one-child case splits a title when it fits.
- Both legacy `:fold` values are inert, not translated: a folded strip has
  bar-only folding by construction (its child is visited with zero-height
  content), so `:hide` and the window-in-the-band it used to mean end up the
  same. Pinned rather than reasoned away.

Oracle: `chrome-fills-do-not-overlap` draws from the baseline rules *plus*
`accordion`, and counts generated plans with a `:strip` bar. The fixture's
`*built-in-rules*` keeps its five members and its docstring now says "baseline",
so a rule added later cannot silently widen the corpus.

Carry-forwards:

- **A ten-child accordion in a 100 pixel tile is a fallback in practice.** The
  density the design's example describes is below the paint floor: eleven
  children need more than 121 pixels to each paint a strip over a 14 pixel gap.
  The fallback is what a user sees. If PHASE-05's visible strips read badly at
  density, the lever is a smaller gap for accordion containers, not a different
  strip height.
- **`bar-request-kind` and `bar-request-height` became public** so `t/rules.lisp`
  can assert a request without reaching inside a struct. Curated-facade
  membership for them is a close-out question, next to `accordion-params` and
  `accordion-move-edge`.
