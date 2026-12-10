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

## PHASE-04 — ordinary titles and the three bar faces

Beyond what the phase sheet records, what must survive:

Semantics, as shipped:

- **One bar per leaf.** `title-request` already answered "does this slot carry
  a bar?"; the ordinary title fills that answer, so "at most one bar per leaf"
  is the placement rule's property and a rule's own request simply wins. The
  shared tab row is the same fact from the other side: the active window child
  is titled there, so `tabbed` windows are never titled twice.
- **Containers are never ordinarily titled.** A container's title is only ever
  a rule's request (`:title` on a container, PHASE-01/PHASE-03's nested tab
  bar). This is what keeps the two shipped layouts' plans identical with the
  option off and on-but-inert.
- **The option is resolved once, from the style the plan carries.** `visit`
  reads `style-title-bars` off the plan's style and carves before
  `leaf-placement`; no tree field, no saved-context field, no rule parameter.
  A style change re-titles on the next plan, which is what makes `set-style`
  work without a tree edit.
- **`visible-p` gates the bar, content visibility gates the child.** The
  ordinary title obeys PHASE-01's F-2 contract: `(placement rect nil …)`
  publishes nothing, because a hidden slot paints nothing.
- **The face is paint-time, not plan-time.**  A bar carries kind, subject and
  active flag; `bar-face` adds the seat's focus at `record-chrome`, so no plan
  field can go stale. Order: a tab bar from the tab pairs (unchanged), a strip
  inactive, a title focused when its subject is or contains the seat's focus,
  active when it is its layout's active child, inactive otherwise.
- **`bar-focused`/`-active`/`-inactive` seed from the shipped palette** and are
  independent of the tab pairs; a bar that took the tab palette is visible as a
  failure because the tests' styles give the two palettes different colours.

Repairs this phase forced (all POL-002 findings, none a design change):

- **Two PHASE-03 tests pinned the shipped `*rules*`** — the reversed-list
  perturbation put `accordion` first and turned them red. They now bind the
  order they step through; the external-symbol assertion stands on its own.
  The plan's PHASE-03 EX-6/VT-4 asked for the shipped order, which contradicts
  STD-001 ("a test that exists only to pin a default is deleted: a default is
  config, not behaviour"); both are reworded, the criteria ids unchanged.
- **Four chrome-headless tests inherited the spawn rule.** `call-with-chrome-
  session` spawned into the first of `*rules*` and waited for every window to
  report a positive plan size. Reversing five rules put `tabbed` first, still
  positive; adding `accordion` (PHASE-03) put a rule with zero-height folded
  content first, so the wait never ended. The fixture now supplies
  `*spawn-rules*` — a latent STD-001 read, exposed by a legitimate new default.
- **The perturbed style sets `:title-bars t`**, so the new option's own
  exposure is covered: the bindings test and the chrome fixtures that assumed
  no bars now supply both their style and their rule.

Carry-forwards:

- **A titled container in a selection outline** is still unasked and unsettled
  (PHASE-01's F-1 note): `selection-outline` draws inside
  `container-entry-rect`, which excludes a container's own title. Nothing
  shipped requests a container title, so no test can decide it yet; decide it
  before a rule ships one.
- **`plans-with-titles` measures presence, not geometry.** The generated
  corpus proves the option is exercised; the exact title rects come from fixed
  cases only. If a future perturbation of the carve is wanted, extend the
  generators rather than the sample count.

## PHASE-05 — camera, maximisation, fullscreen and the v0 restart

Beyond what the phase sheet records, what must survive:

Semantics, as shipped:

- **A zoom publishes no other bar; a maximised one publishes exactly one.**
  `show-zoom` replaces the plan's bar list. Fullscreen: empty. Maximised: one
  `:title` bar for the *window*, at the top of the padded maximised tile, as
  high as the title the normal plan already had for it (`maximised-title`),
  capped at one less than the tile's height so a client row remains.
- **"A shared tab row alone supplies none" now means what it looks like.** The
  tab row is not a title, so a maximised window whose group shows only tabs gets
  no bar — the group's tile is already the frame. A titled container (PHASE-01
  F-1's nested tab bar, PHASE-04's option) does supply one.
- **A title "represents" a window it contains.** `maximised-title` prefers the
  window's own title, else the innermost group title whose container holds it.
  The bar's subject becomes the window, so the face and the PHASE-06 region
  answer for the window, not for the group.
- **A zoom hides container entries, and `bar-shown-p` now admits the zoom's own
  bar.** PHASE-02 implemented EX-3's "fullscreen shows no bar" by hiding every
  entry; without this the maximised title would have been published and then
  dropped by the chrome, invisible in `plan-bars` but absent from the screen.
  The rule is `(eq (bar-subject bar) (car (plan-zoom plan)))`.
- **The maximised title's face is active, not inactive.** A maximised plan's
  children are all windows, so no layout says which child is active;
  `bar-subject-active-p` reads the *pre-zoom* rule plan through `maximised-title`
  and the zoomed plan's `plan-zoom`, giving :active while the seat's focus is
  elsewhere and :focused when it is there. Nothing in the saved state or style
  records this.
- **The camera is translation, not geometry.** `show-camera` moves tiles and
  entry rects and records the camera; bars are derived from the shown plan's
  rects, so they move by construction. `t/properties.lisp` pins the consequence
  rather than the mechanism: a tab switch under a followed camera proposes no
  new size, and the hidden tab keeps the visible tab's extent.
- **The restart contract needed no codec change.** `encode-rule` already wrote
  `(package-name symbol-name)`; the v0 prototype could not be named by orrery
  because it lived in the user's package, which the prototype registered as
  `("ORRERY" "ACCORDION")` by hand. Now `ORRERY:ACCORDION` exists, that pair
  resolves through the existing lookup, params arrive as data (the per-rule
  plist key `:accordion`), and a fresh save names `("ORRERY.MODEL" "ACCORDION")`.
  Both legacy `:fold` values (`:hide`, `:window`) fold bars only.

Repairs this phase forced:

- **`show-zoom-keeps-every-plan-slot-it-does-not-change`** allowed three slots to
  differ (`:windows :containers :zoom`); the bar list is now a fourth. A POL-002
  style repair, not a design change.

The config (`~/.config/orrery/init.lisp`), change stated plainly:

- Removed the prototype `accordion` defun, its `(setf (rule-traits 'accordion)
  …)` override and its duplicate `(setf *rules* (append *rules* '(accordion)))`
  registration; the comment now records the promotion and the unchanged params.
- Kept `fold` and `fold-root`: they select the built-in through `'accordion`,
  which is now `ORRERY:ACCORDION`.

Carry-forwards:

- **VA-1's live half is not run in the jail.** No wayland display: form 51 of
  the config (`orrery:start :display "wayland-1"`) and form 52 (slynk) fail for
  environment reasons. What was checked in a fresh image: every other form
  loads, the config defines no `accordion`, the built-in is fbound, appears once
  in `*rules*` with its traits, and both commands still exist. The user should
  run `just nested` (or start orrery) once on a real display before close.
- **A folded leaf's zero-height rect and a gap** (PHASE-01's F-6 note) is still
  open; nothing here touches it.

## PHASE-06 — the press: region, metadata and River's named surface

Beyond what the phase sheet records, what must survive:

Semantics, as shipped:

- **River names, orrery decides.** A press on a strip arrives as
  `river_seat_v1.shell_surface_interaction` carrying the `river_shell_surface_v1`
  river hit tested in the frame it has on screen. `PRESS-STRIPS` resolves that
  name against the live table (`NAMED-CHROME-SURFACE`) and acts only when the
  activation it finds still holds: the cell the plan was drawn from is still the
  current one, the activation's window is still its subject or inside it, and
  the subject is still in that cell's tree. A stale strip therefore focuses
  nothing; it does not focus *something else*. The staleness is real and
  expected: chrome is applied in river's render phase, after the manage
  sequence, so the item a press resolves against was drawn from the previous
  sequence's plan — the cell guard and the holds check are what make that
  harmless.
- **Primary seat only**, and the recording is consumed whichever seat sent it,
  so no press is acted on twice (`PRESS-STRIPS`); a removed seat's pending name
  goes with the seat (`MARK-SEAT-REMOVED`).
- **`PRESS-STRIPS` runs right before `ARRANGE`**, so the focus a press produces
  is the one this sequence arranges for, and the sequence that arranges it is
  also the one that repaints (a title replaces the strip).
- **The input region is derived, not remembered.** `APPLY-INPUT-REGION` gives
  the whole surface to a strip that takes a press and an empty region to
  everything else; `INPUT-REGION-CHANGED-P` decides when that must be re-sent —
  a change of taking-a-press, or of the box while taking one. A move alone
  changes nothing (the region is surface-local), and a press on another window
  changes nothing either.
- **Activation is content.** `SAME-STRIP-ACTIVATION-P` is part of
  `SAME-CHROME-CONTENT-P`: two items with the same picture and size but a
  different press are different content, because the region follows the press.
  Without this a strip whose box changed would keep its old region.
- **Only a folded strip takes a press.** `BAR-ACTIVATION` answers for a `:strip`
  bar alone, and for a container's bar it takes the container's active window
  through the *plan's* actives, so a container holding no window takes none.

Repairs POL-002 forced (both found by `just perturb`, neither a design change):

- **A fixture helper name was defined twice, in two suites.** The new headless
  helper `placed-bar-of (subject)` shadowed the pure-chrome suite's
  `placed-bar-of (plan window)` — the same symbol in `orrery/tests`, in
  `t/chrome-headless.lisp` and `t/chrome.lisp`. `just test` never saw it (each
  suite runs in its own image); the perturbation child loads both systems, so
  the second definition won and five CHROME tests died with "invalid number of
  arguments: 2". Renamed to `SETTLED-BAR-OF`; a sweep of every `defun`,
  `defmacro`, `defvar`, `defparameter`, `defclass` and `test` name across
  `t/*.lisp` and `t/fixtures/*.lisp` now reports no other duplicate.
- **The new headless test spawned under the live `*RULES*`.** Reversing the
  shipped order (`just perturb rules`) put `accordion` first, whose folded
  children have no area, and the fixture's wait for planned sizes never ended.
  The "spawn under the fixture's rules" prelude existed inline in
  `CALL-WITH-CHROME-SESSION`; it is now the `WITH-SPAWN-RULES` fixture, used by
  both that and the new test (STD-003, one helper per idea).

Timing (VA-1), `scripts/time-tests.lisp`, before = `1da94e57`, after = this
phase's tree, same host and image:

| suite | before | after | delta |
| --- | --- | --- | --- |
| unit, 2374 → 2396 tests | 5.7511 s | 5.7461 s | −0.005 s (22 new tests total 0.004 s) |
| integration, 173 → 174 tests | 82.87 s | 83.49 s | +0.62 s (one new test, 0.81 s) |
| CHROME-HEADLESS | 10.85 s | 11.63 s | +0.78 s (the same new test) |

No existing test grew by more than 0.5 s (integration) or 0.02 s (unit): the
region and activation reconciliation costs nothing measurable per manage
sequence.

Carry-forwards:

- **A helper name may not be repeated across suite files.** `just test` runs
  each suite in its own image, so a duplicate is silent there; only
  `just perturb`, which loads both systems in one child, sees it. Worth a check
  of its own (offered as a backlog item, not taken here).

## Conformance, at the handover to audit

`doctrine slice conformance 24` at the handover to audit, after PHASE-07 and
its delta `[fcdf372f, b56b90b2]`: 31 undeclared, 3 undelivered, 31 conformant.
Neither class is a code defect; both are records to dispose at audit.

Undeclared at handover, and what each is: `.doctrine/**` (the slice's own
design, plan, notes, review ledgers, the DEC-240/241 records, a backlog chore
and one memory item) — knowledge, not source, riding inside phase ranges that
cannot exclude the doctrine committed between code commits; and `AUTOLITH.org`,
`flake.lock`, `flake.nix`, which are the user's own working-copy edits, left
uncommitted by intent. `scripts/perturb-defaults.lisp` was the last code path
the slice touched without a selector (PHASE-03/04); it is now declared, as are
`t/bindings.lisp`, `t/commands.lisp`, `t/fixtures/styles.lisp` and
`t/layers.lisp`, which PHASE-04 changed and the plan's selector list never
named — a *plan* under-declaration, not scope creep. `src/model/neighbour.lisp`
and `t/neighbour.lisp` join them with PHASE-07's focus repair.

The deltas were wrong before the repair, and the reason is worth keeping
(`mem.pattern.doctrine.late-completed-flip-rebinds-delta`): a phase flipped
`completed` *before* its code commit lands (as PHASE-03, PHASE-04 and PHASE-06
were) gets its boundary auto-bound to whatever HEAD was at the flip, which was
zero-width. PHASE-01's was `cb0915fb..cb0915fb` — empty — and PHASE-06's was
`1da94e57..1da94e57`, the previous phase's doctrine commit. Every row now
names its real code: PHASE-01 a range over its two commits, PHASE-02..06 each
its single commit, all recorded with `record-delta`.

Undeclared, and what each is:

- `.doctrine/review/109*`, `.doctrine/slice/024/*` — PHASE-01's range spans its
  doctrine commits, so its review ledger and the slice's own files appear. They
  are knowledge, not source; the range is honest about the phase's two code
  commits and cannot exclude the doctrine between them (one delta row per
  phase). Disposed here: not source, no selector wanted.
(Superseded at the PHASE-07 handover: those selectors are now declared — see
the updated count above.)

Undelivered selectors: `src/model/resize.lisp`, `t/fixtures/pointer.lisp`,
`t/tree-literal.lisp` were declared and no phase touched them. The first two
were foreseen work that proved unnecessary (a strip needs no resize special
case; the existing `t/fixtures/pointer.lisp` virtual pointer served the witness
as it stood); `t/tree-literal.lisp` likewise. Over-forecast, not omission.

`doctrine slice verify-vt 24` at the PHASE-07 handover: 33 of 35 PASS, two
FAIL, both *keyword mandates*, not behaviour:

- **PHASE-02 VT-2, keyword `bar-seam`.** The behaviour is pinned
  (`a-nested-bar-on-the-seam-abuts-the-outer-bar`, `t/chrome.lisp:535`: the
  outer bar's last row and the inner's first share an edge, no gap and no
  overlap) but the literal token never came to be. It was PHASE-02 vocabulary;
  PHASE-07's flush model made abutment the general case and renamed the concept
  (seam, abutment, give-way). Disposition: plan amendment at reconcile —
  drop the keyword; do not sprinkle the token into a comment to satisfy a grep.
- **PHASE-07 VT-5, keyword `default-style`.** This one is a *governance
  conflict*, not drift: DEC-048 (user-decided) says "no test may break when the
  default style is edited; every test supplies its own style", so a test named
  in `t/style.lisp` that reads `default-style` is forbidden. VT-5's "and the
  shipped style's bars and rings are the designed ones" must be retired from
  the plan rather than satisfied. Needs the user's ruling at audit.

### The two VT gaps closed, and what closing them added

`verify-vt` failed two PHASE-06 criteria on keyword mandates: VT-1 wanted
"target" in `t/chrome-applier.lisp`, VT-3 wanted `strip-event-secondary-seat`
in `t/seat.lisp`. Both were *plan vocabulary* the tests had not adopted, and in
both cases the behaviour was really tested — but taking the mandate seriously
found one genuine gap and one thin test:

- VT-1: every region test changed whether a strip takes a press, or its box,
  and none changed only the *target*. That case is now pinned
  (`a-draw-that-changes-only-the-target-keeps-its-region-and-commits`): the
  same box with a different window commits, and needs no new region. Drop
  `STRIP-ACTIVATION` from `SAME-CHROME-CONTENT-P` and it fails; the pin is
  what makes that line load-bearing rather than incidental.
- VT-3: the secondary-seat test asserted the focus and the consumption, not
  the *open child*, so it could not have caught a press that expanded the
  container without moving focus. It now also checks both seats' histories and
  the container's active window — opening follows the active window, so those
  two are the picture.

`just gate` at this point: 12412 checks, 0 failures, lint 0 warnings;
`just perturb`: pass.

## PHASE-07: the flush model lands, and two rules it made unreachable

`src/model/chrome.lisp` now frames the item: a window's item is its own bar's
published tile bounds when it has one, else its placement rect; the style's
rings are drawn outside it, innermost first, so they take no space and paint
over whatever lies beyond. A bar is its reserve at the tile's full width, one
height the style's `:bar-height`, with a 1px inner border drawn last.

Corrections found on the way (all in `src/model/`):
- the strip picture was handed the plan's windows rather than the placed
  windows, so a window's own bar never cut its ring (`strip-fills` now reads
  placed bars and cuts every band on the top strip, reserving none);
- `giving-way-edge` returned the intersection of two different units (a window
  rect and a bar rect) and gave a nonsense `:rect` to the float branch, which
  then treated an empty rect as "cut everything"; the two cases are now one
  function pair over the placed bars outside the item, and the float branch
  takes the float rect alone;
- `window-item-rect` returned the leaf outset instead of the bar's tile bounds,
  inflating every unreserved ring by the gap shares (92 → 56 failures once
  corrected);
- `placement-rect` is read off the placement rather than recomputed from
  `(leaf-outset placement …)`; for a window with its own bar they now differ,
  and the placement *is* the flush tile;
- a bar's `placer` and `bounds` are set inside `applied-bars` from the
  container's placed tile, so they exist before anything asks for them.

Directional focus now reads the item, not the placement: `PLAN-ITEM-RECTS` is
the one reader of "what the picture shows" — a window's own shown bar (its tile
bounds, so a folded leaf's strip is an item) else its visible placement — and
`plan-neighbour` uses it for both its candidates and its starting rect. Before
this, a folded leaf was invisible with zero height, so `focus :top`/`:bottom`
could not cross an accordion's items at all. The component order is now
`chrome` before `neighbour`.

Two rules the flush model leaves without a witness:

1. **Give-way is unreachable for tiled trees.** A bar's reserve is its tile's
   top band and the content begins at that band's lower edge, so a nested bar's
   planned top equals the bar-above's lower edge and DEC-224/233's
   *strictly-below* test is never satisfied. Bars abut instead — which is the
   design's stated claim for this geometry. The relation is still live for a
   ring: an item whose first painted row lies below a bar's lower edge (a float
   over a bar) still gives way. The design's verification row "Equal-subject
   give-way cuts a nested bar" is therefore stale; it now reads as abutment,
   with the ring case carrying the relation. Reconcile should say so.
2. **The tab separator's colour and the 1px border's position inside a tab bar
   are implementation choices the design does not name.** A shared tab bar now
   draws tabs and separators under the border, so the separator is full-height
   and the border crosses it; the separator takes the inner ring's width and the
   focused ring's colour. Tests pin both. Design has no sentence for either —
   the reconcile list carries it.

Two more left open by this phase:

3. **A folded container's strip names a window focus cannot reach.** The strip
   belongs to the container entry, and the window it names sits inside a hidden
   entry: invisible, with no bar of its own. Clicking a strip already activates
   the window it names, so directional focus onto one is a gap rather than a
   defect — the design does not state it. Candidate for a backlog item at
   reconcile.
4. **Bars paint over a float's rings.** Chrome is one list in plan order, so a
   bar drawn after the float covers the float's ring band; nothing orders chrome
   globally. The fill oracle cannot see this (it compares chrome items with each
   other, and a ring under a bar is not an overlap of boxes). Whether the ring
   should reach under a bar, or stop at it, is a design question — reconcile.

Coverage note: with the give-way relation unreachable among tiled bars, two
tests carry it — the float exemplar's cut and one chrome ring test. Mutating
`giving-way-edge` to nil fails exactly those (5 assertions) and nothing else;
mutating `bar-box` to overlap its neighbour fails the seam oracle 52 times.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-11 · audit · ef45e002

### Produced
- PHASE-01..07 done — bars in the model, chrome paints them, a bar per window,
  shared tab bars, the accordion, the press, and the flush picture the user read
  (`702e78e0..23e9181b`; per-phase boundary rows on `dispatch/024`)
- DEC-240 — an accordion child with a zero-height display keeps its bar as a strip
- DEC-241 — a bar paints its reserve; tile and item are different rects, and an
  item's rect includes its own bar
- `bars.svg` — the geometry figure, the artefact the user's readings corrected
- `[selector]` rows for every path the slice touched (PHASE-07)
- RV-109 and RV-110 — initial bar model implementation reviews
- RV-111 and RV-112 — ring give-way and flush-bar design reviews
- PHASE-08 — rings are screen chrome, raised above bars: a post-audit-handover
  defect fix the user's look caught (the ring's top and bottom bands were under
  the neighbouring bars, and a folded strip's ring never appeared at all)
- DEC-242 — a ring is a raised screen surface with an empty input region;
  shadows stay decorations below
- EVD-003 — the protocol's decoration rendering order and `hide` semantics,
  with the model's own strips as the control
- RV-113 — audit, visual repairs `b72ffd2c` and `b8069f21`, and reconciliation
  brief with gate, integration and perturbation evidence

### Learned
- mem.pattern.orrery.green-model-vs-the-picture — oracles prove invariants, not
  the picture; the human's look is the witness, and an early figure settles
  geometry that prose cannot
- mem.pattern.doctrine.vt-keyword-vs-accepted-decision — a VT keyword can mandate
  testing what an accepted DEC forbids; retire the clause, do not satisfy it
- mem.pattern.doctrine.late-completed-flip-rebinds-delta — why PHASE-06 needed
  its recorded delta rewritten

### Open
- QUE-014 — where a ring meets an adjacent bar: under it or over it (answered
  by DEC-242's role change; reconcile it against the record)
- give-way among tiled bars is unreachable; the design's equal-subject row and
  its verification row still describe a cut that flush bars cannot produce
- a folded *container*'s strip names a window directional focus cannot reach
  (clicking it works) — backlog candidate, not minted
- a ring's 3px band swallows no press now (empty input region); the press
  reaches the bar underneath. Intended, not witnessed by a test
- PHASE-07 VT-5 — keyword `default-style`; DEC-048 forbids the test, so the
  clause needs retiring by plan amendment (user's ruling)
- the tab separator's colour and the 1px border's position inside a shared tab
  bar are implementation choices the design does not name
- RV-114 and ISS-032 — final verification record and float stacking repair on
  `main` at `f14951f1`

## RV-113 visual repair

The live crops supplied on 2026-12-10 added F-13 through F-15. The three
symptoms came from independent ways an unfocused ring could cover the focused
item or ring after PHASE-08 moved rings onto screen surfaces. The repair also
implements F-1's shown-item rule.

DeepSeek through Quotient worked on source tracing, pixel regressions, border
rendering, and unit and integration fixtures. The seat completed the ring
visibility and stacking changes, corrected the remaining fixture expectations,
and inspected before and after crops from a real headless River session.

| Pass | Profile | Cost (USD) | Outcome |
| --- | --- | ---: | --- |
| Source tracing | research | 0.017 | Two calls reached ceilings before a verdict. The seat traced the paint order and reproduced the pixels. |
| Regression tests | implement | 0.167 | Three useful pixel controls. The seat corrected which row the client-side assertion sampled and replayed all three on the original source. |
| Model | implement | 0.108 | Added ring-strip border and clipping primitives. The seat finished the shown-item traversal and ordering and handled one-pixel placements. |
| Live chrome fixtures | implement | 0.021 | Updated the tab-switch surface expectations. |
| Unit fixture adaptation | write | 0.020 | Updated expected paint and hidden-window checks. The seat corrected four create, destroy, or visibility assertions. |
| Fault witness | write | 0.003 | Moved the fault to a redraw of an already-visible window's ring and kept the original cleanup assertions. |

### Desktop follow-up on b8069f21

F-16 moves the frame around the shared tab bar and its full direct pane.
F-17 preserves the two vertical borders and single shared seam through
adjacent folded strips. Captures and pixel checks on headless River also
replayed F-13 through F-15. The source and test changes are in b8069f21.

| Pass | Profile | Cost (USD) | Outcome |
| --- | --- | ---: | --- |
| Shared pane | write | 0.012 | Drafted the model change. The seat corrected pane matching and kept hidden and visible tab sizes equal. |
| New pixel tests | write | 0.014 | Drafted both regressions and the nested split control. The seat corrected the edge colours and absolute rows, then ran the red-to-green replay. |
| Related fixtures | write | 0.039 | Updated fixture prose. The seat aligned existing assertions with the new dimensions and paint order. |
| Default perturbation | judgement | 0.002 | Both suites passed in Quotient's isolated runtime. The seat ran the clean gate and a separate headless chrome run. |
