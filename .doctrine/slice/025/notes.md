# Notes SL-025: Commands resolve the cell that shows their window

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-10 · PHASE-05

### Produced

- `showing-cell` (`src/wm/context.lisp`), exported from `orrery.wm` and
  `orrery`, in `t/layers.lisp`'s facade list. Seven behaviour tests in
  `t/context.lisp`, one thread-guard test in `t/cell.lisp`.
- PHASE-03 and PHASE-04 phase sheets, authored ahead of their execution.
- `ISS-033` filed for the pre-existing `FACADE-EXPORTS-PUBLIC-API` red.
- `ISS-034` filed: the perturbation driver's `every` over `(:unit :integration)`
  short-circuits, so a red unit suite hides the perturbed integration run.
- One behaviour test in `t/commands.lisp`,
  `edit-float-box-on-a-window-another-context-holds-writes-nothing`, with its
  fixture `float-elsewhere-wm` (a float held only by an unpresented context).

### Learned

- **A tree literal is not a tree.** `make-test-wm`'s `:tree` runs `tree-of` on a
  non-container, so `(list window)` is parsed as a tree *form* and dies in the
  destructuring-bind at `(RULE PARAMS &REST CHILD-FORMS)`. Say
  `(list 'share-h nil window)`.
- **`contexts-wm` cannot build a float.** Its `cell-spec` makes trees only; a
  context spec passed straight to `make-test-wm` accepts `:floating`, `:plan`
  and `:name`.
- **The design contradicts itself on `showing-cell`'s thread note.**
  `design.md:175-176` says the block carries "only the WM-thread note"; the block
  at `:141-151` has no such sentence, and `:179-181` establishes the fact it
  would state. The source follows the block. Fixing it needs a design amendment,
  which needs the user.
- **Tautology watch.** `(is (eq (context-cell (current-context wm))
  (presented-cell wm)))` is `presented-cell`'s own definition; a test that asserts
  it cannot fail. Design row 6's second column is definitional for the same
  reason, so the row is met by asserting the *contrast* instead.
- **Two review children in one worktree race ASDF.** Run the suite once, in the
  seat, and give reviewers the output.
- **A test of a wrong-cell write needs to count the edit.** A box belongs to the
  window, so a write aimed at the wrong cell leaves the tree, the floats, the
  focus and the hint all `eq`; only "the edit was never called" and "the box is
  unchanged" catch it. Assertions that pass either way are not the test.
- **`just perturb` reports half its evidence when the unit suite is red.** The
  child runs `every` over `(:unit :integration)` (`scripts/perturb-defaults.lisp`),
  so the integration suite never starts and the log says nothing. `ISS-034`.
  POL-002's integration half cannot be collected on any slice that ends on a known
  red; the driver has to run every suite and quit 1 afterwards.
- **Three fixture facts, each worth a run**: the cells of every context are
  `context-cells` (`wm-contexts` is not in the test package); outside
  `run-command` there is no `*wm*`, so a seat comes from `(first (wm-seats wm))`
  and never `(current-seat)`; an unexported command is named
  `orrery.commands::edit-float-box`, as `t/commands.lisp` already does for
  `float-focused-p`.

### Open

- **Awaiting the user's assent (design act).** Add `On the WM thread only.` as a
  final docstring line in `design.md`'s `showing-cell` block (`:151`), in the same
  block's quote in `commitment-ledger.toml` (`C-07`), and in
  `src/wm/context.lisp`. Design run is `locked` at revision 63; RV-115 is already
  stale and would need a fresh pass over the change. Until then the docstring is
  the design's verbatim text and the guard is proved by test rather than stated.
- Design row 6 of the resolver table (`design.md:486`) is met by the contrast
  assertion, not the identity: an oracle should re-read this at close.
- **A gate waiver is the user's, and it got sharper.** The slice cannot prove
  POL-002 as written: `ISS-033` makes the perturbed unit suite red, and `ISS-034`
  means the perturbed integration suite never runs behind it. Put to the user
  before `/close`: fix `ISS-033` (one facade line) and `ISS-034` (the driver's
  `every`), or close with POL-002's unit half green but for `ISS-033` and its
  integration half uncollected and named.
- `unit: 5.5 s, over its 5 s budget` — the suite's timing note is near its budget;
  the new tests spend some of it.
- **A second design amendment, same act.** `design.md:169-171` says `swap-last`'s
  two resolutions are "two different questions". After PHASE-03 they are one
  question asked twice (the site resolves the focus's cell; `edit-focused-window`
  resolves it again), which the design tolerates for `group` in the sentence
  before. Prose only; no code changes. The phase sheet records the contradiction.
- **Neutrality of PHASE-03's renames rests on unreachability.** `focus-last`,
  `swap-last`, `focus-other-layer` and `toggle-zoom` now stop on a NIL cell where
  they previously proceeded with the presented cell. The reviewer traced every
  path that writes a focus occurrence and found none that leaves one behind in a
  cell that stops holding its window; the audit's oracle should re-read that
  claim rather than the counts, and `CHR-032` re-reads it once a second context
  is shown.

## 2026-12-10 — PHASE-03 and PHASE-04 executed

`src/commands/commands.lisp`: nine sites ask `(showing-cell <their subject>)`
instead of `(presented-cell)` — `float-focused-p` (optional cell),
`edit-focused-window`, `focus-in-layer-order`, `focus-last`, `swap-last`,
`focus-other-layer`, `toggle-zoom`, `focus`, `group` — plus `focused-neighbour`
taking a required cell. `src/wm/seat.lisp`: `click-focus` and, in
`src/commands/commands.lisp`, `edit-float-box`.

**The refusal, stated as the design's one exception.** `edit-float-box` naming a
window no presented cell shows now writes nothing. It used to write that
window's own box with the presented cell's area and style: `floating-box`'s
setter is cell-blind (`WM.LISP` — a box belongs to the window, and the cell
argument is declared ignored), so a NIL cell is not a type error there but a
wrong write. No command reaches that branch while one context is shown — both
callers (`stretch-float`, `nudge-float`) hang off a `float-focused-p` that has
just asked the focus's own cell — and `CHR-032` re-reads it once a second
context is shown.

**The guard-removal demonstration.** With `edit-float-box`'s `when cell` deleted
after the phase was green, its test failed twice:

```
the edit ran 1 time(s)
f's box is unchanged
```

The `eq` assertions (tree, floats, focus, hint) passed with the guard removed,
which is the finding worth carrying: a wrong-cell write leaves every `eq`
holding. The guard was restored from the copy taken before the deletion, and the
suite returned to its baseline.

**Census after both phases.** `commands.lisp`: ten `showing-cell`, twelve
`presented-cell` (the design's kept rows), one `cell-holds-window-p`
(`carry-item`). `seat.lisp`: one `showing-cell`, two `presented-cell`
(`press-strip`'s staleness test and the focus-sending loop), no
`cell-holds-window-p`.

## 2026-12-10 — design review RV-115: what a further pass would probe

RV-115 concluded with 13 findings (4 major, 6 minor, 3 nit). Each was checked
against the source before disposal; all held, F-12 only partly — two of its
three citations were definition lines, and `arrange`'s was already the read
line. All 13 are disposed `fix-now`; the four majors carry routes (`dedupe`,
`review`, `control`, `review`).

Repairs landed at design revisions 46 and 49: the six sections, DEC-244 and
DEC-245 amended on the user's assent, `README.md` added to the file table and to
the selector set, CHR-033's body widened to prose outside `src/` and `t/`.

The pass is now stale — the design changed after RV-115 concluded, so every
section attestation was invalidated and a fresh pass is needed before the lock.
It should probe:

1. **The repairs.** That each of the 13 landed and that no new inconsistency
   came with it: the guard's home is stated one way (sec-02, sec-04's heading
   and body, DEC-245); the reads-by-default table has six rows citing read
   lines; the question vocabulary has six values, with `move` filed under
   `history`; the diagram carries the writer edge `render → wm-rendered-cell`
   and the focus-history edge into `presented-cell`; `README.md` is in the file
   table, in the selectors and in CHR-033.
2. **The tension F-4 opened.** `float-focused-p`'s NIL branch is a path choice,
   not a refusal: the caller's tile path then runs against the presented cell.
   The guard table now says so and *Two cells in one command* carries the
   consequence. A pass should check that wording against
   `src/commands/commands.lisp:32-36` and its seven callers, one of which
   (`edit-focused-window`) passes a cell and six of which do not.
3. **The cost claim.** `group` and `swap-last` resolve more than once, and the
   design says so instead of claiming one walk per command. A pass should
   confirm it against the callers of `edit-focused-window` (two) and
   `focused-neighbour` (two).
4. **What is deliberately not in prose.** F-3 is routed `control`: the
   `edit-float-box` criterion lives on RV-115, not in the design's verification
   table, and `/plan` transcribes it from there. A pass should confirm the
   design does not need to carry it after all.

Counts are a snapshot and are not worth a pass's time; section 1 says so.
