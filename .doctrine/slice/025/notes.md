# Notes SL-025: Commands resolve the cell that shows their window

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: <yyyy-mm-dd> · <PHASE-NN | stage> · <head-commit>

### Produced

### Learned

### Open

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
