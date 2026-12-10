# Notes SL-025: Commands resolve the cell that shows their window

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-10 · PHASE-02 · 951f1bb0

### Produced

- `showing-cell` (`src/wm/context.lisp`), exported from `orrery.wm` and
  `orrery`, in `t/layers.lisp`'s facade list. Seven behaviour tests in
  `t/context.lisp`, one thread-guard test in `t/cell.lisp`.
- PHASE-03 and PHASE-04 phase sheets, authored ahead of their execution.
- `ISS-033` filed for the pre-existing `FACADE-EXPORTS-PUBLIC-API` red.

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

### Open

- **Awaiting the user's assent (design act).** Add `On the WM thread only.` as a
  final docstring line in `design.md`'s `showing-cell` block (`:151`), in the same
  block's quote in `commitment-ledger.toml` (`C-07`), and in
  `src/wm/context.lisp`. Design run is `locked` at revision 63; RV-115 is already
  stale and would need a fresh pass over the change. Until then the docstring is
  the design's verbatim text and the guard is proved by test rather than stated.
- Design row 6 of the resolver table (`design.md:486`) is met by the contrast
  assertion, not the identity: an oracle should re-read this at close.
- `unit: 5.5 s, over its 5 s budget` — the suite's timing note is near its budget;
  the new tests spend some of it.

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
