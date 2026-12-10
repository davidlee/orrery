# SL-025 — the plan behind the phases

Five phases. The order is forced by three facts about the change, not by taste.

## Why the rename comes first

`showing-cell`'s body is `presented-cell`'s cell, tested for membership. Until
the accessor carries its new name there is nothing for the resolver to call. So
PHASE-01 renames and PHASE-02 adds. The reverse order would have the resolver
call a symbol the phase after it retires — one rename inside another.

The rename cannot be split across phases either. A Lisp image will not load
half a tree: renaming `src/` without `t/` leaves 300 occurrences in the suite
pointing at a symbol that no longer exists, and the phase would end red. So
PHASE-01 carries all of it — six source files, twenty-four test files, the
README — and is large in line count and small in risk, because the compiler
enumerates the work and every changed test line must differ only in spelling.

That check is the slice's closure criterion (DEC-247) and it belongs to the
phase that could break it, not to closure. PHASE-01's `VA-2` is the one place a
careless `sed` gets caught: normalise the old name to the new on both sides of a
`jj diff` and the two sides must be identical.

## Why the resolver gets a phase to itself

With no caller, `showing-cell` can be wrong in only the ways its own tests can
see: membership of the tree, membership of the floating list, NIL for a window
another context holds, NIL for a NIL window. Six assertions, no command. If the
contract is wrong, the mistake is found here rather than inside eleven sites
that all assume it. This is the phase where the design's two-cell table becomes
behaviour.

## Why the sites split in two

The table divides the resolver's sites by what their subject is, and the plan
follows the table:

- PHASE-03 — subject is the focused window. Nine sites and `group`'s new call,
  all of which take their answer from DEC-095's guarantee, and none of which can
  be reached today with a NIL answer.
- PHASE-04 — subject may be a window from elsewhere: `click-focus`'s click and
  `edit-float-box`'s `WINDOW`. They are the slice's only behaviour change, and
  the honest way to state it is narrower than the design's first phrasing:
  `click-focus`'s refusal is reachable from a click, but `edit-float-box`'s is
  not reachable from any command while one context is shown — its two callers,
  `stretch-float` and `nudge-float`, are both entered only under a
  `float-focused-p` that has just asked the focus's own cell. So the guard earns
  its place as the helper's contract (a NIL cell would reach `floating-box`'s
  cell-blind setter) and the test states the helper's behaviour, not a command's.

Two phases, not one, because they prove different things. PHASE-03's exit is
"the site pattern holds and nothing moved", PHASE-04's is "the refusal is real,
and here is the assertion failing without its guard". A single phase would let
the second claim ride on the first phase's green suite.

They do not run in parallel. Both write `src/commands/commands.lisp` (PHASE-03
through the guards and `group`, PHASE-04 through `edit-float-box`), and the
sequencing reviewer would rightly call a parallel pair that shares a file a
conflict waiting to happen.

## Why closure is its own phase

Two of the design's obligations are not code and cannot be satisfied by the
compiler here: the census over prose, and SPEC-001 (outside a worker's landing
scope, so it lands beside the phase on entry). The config the design puts with
the phase that lands the rename, and PHASE-01 does. Leaving them to whichever
phase happened to pass nearby
would leave the slice green with a live binding document still naming a retired
symbol — which is exactly what a review pass found at revision 50.

The census is a pre-closure check, not a test (the design says so), so it is a
`VA` on the last phase with the command recorded in the notes. The
default-perturbation run (POL-002) also belongs here: it is the slice's ending,
and running it earlier would only re-run it.

## What the plan deliberately does not do

- **Five of the six defaulted reads.** `write-float-box`, `arrange`,
  `drag-live-in-p`, `drag-start-site` and `drag-finish` keep theirs, and
  removing them so the compiler runs the census is IMP-114's work. The sixth
  does not survive: `focused-neighbour` takes its cell here, so its defaulted
  read of `fresh-plan` goes with it. PHASE-05/EX-1 counts five, not six.
- **The `move` / `focus-sibling` / `move-edge` divergence.** Those three ask
  `float-focused-p` (the focus's cell) and then act through the selection, which
  DEC-248 keeps on `presented-cell`. Under a pad the two would disagree. The
  plan changes nothing there — they pass no cell — and IMP-058 and IMP-114 own
  the settlement.
- **The `carry-item` collision.** Its item comes from one cell and its move's
  context from another. The plan changes nothing there: the site keeps asking
  `presented-cell` and keeps its membership test, and the design records the
  collision for IMP-114.
- **Prose outside the documents the file table names.** CHR-033 sweeps the
  docstrings and `t/` commentary after the slice; squeezing it in here would
  widen the census past what the design committed to.

## Where the plan is thin, and what would show it

- **A misclassified site is invisible.** With one context presented every name
  answers the same cell, so a site filed under the wrong name passes every test.
  CHR-032 re-reads the table when a second context is shown; nothing in this
  plan closes that gap, and the design accepts it (DEC-247).
- **`float-focused-p`'s optional cell.** Only `edit-focused-window` passes one;
  the other six callers keep resolving. The parameter is therefore exercised in
  one direction only. If PHASE-03's read finds an extra caller that already has
  a cell, the honest answer is to pass it, not to widen the helper again.
- **The config edit is reported, not proved.** STD-001 forbids a test reading
  the user's config, so PHASE-01's `EX-6` (the edit, in the phase that lands the
  rename, as the design's file table says) and PHASE-05's `EX-3` (the read-back) are
  human-visible reports rather than gates. That is the only obligation in the
  plan that no instrument checks.
- **The symbol prints uppercase.** `CURRENT-CELL` survives a lowercase sweep at
  `src/wm/wm.lisp:562`, `t/cell.lisp:245` and `t/properties.lisp:2282`, so the
  census is `grep -rin` and the spelling-only diff normalises case-insensitively.
  A case-sensitive instrument would pass the whole slice and leave three stale
  names, and would fail the one repair that fixes them.
- **`t/layers.lisp` holds the facade's exact export set.** `facade-exports-public-api`
  asserts ORRERY's external symbols are *exactly* `*facade-exports*`, so any
  phase that adds an export must name it there or `just gate` reddens with
  "unexpected ORRERY exports". PHASE-02 carries that edit. The repo has been
  bitten by this before (review-049, review-053, review-083).
- **One stale citation the plan inherited, now corrected.** The design cited
  `window-cells` at `src/wm/context.lisp:104`; the resolver this slice inserted
  above it moved the `defun` to `:118`. Corrected at reconcile, with the other
  design prose (RV-118 F-6's neighbourhood); no exit criterion depended on it.

## A note on the `VT` rows that name source files

Five verification rows point at a source or spec file rather than a test
(`PHASE-01/VT-2`, `PHASE-02/VT-2`, `PHASE-03/VT-1`, `PHASE-04/VT-2`,
`PHASE-05/VT-1`). They are existence floors the mechanical gate can check, not
behavioural proof: they say the name landed where the phase promised. What each
of those phases actually claims is proved by the `VA` row beside it, and the
ledger maps them separately.

## Risks the phases carry

| risk | where it would bite | mitigation |
|---|---|---|
| a spelling-only rename drifts into an assertion | PHASE-01 | `VA-2`'s normalised diff, before commit |
| the resolver's NIL contract is wrong | PHASE-02, then eleven sites | six behaviour tests with no callers |
| a guard is dropped while adding another | PHASE-03 | `VA-1` reads each site, `VA-2` counts the membership tests |
| the new guard test certifies nothing | PHASE-04 | `EX-4`: the assertion is shown failing without the guard |
| the census passes while a document still names the symbol | PHASE-05 | `EX-1` names every document; the spec is a `VT` |

## Sequencing, and why the ledger has no `needs` edges

Each phase's entrance criteria name the whole preceding phase's exits, so the
dependency is simply "the phase before". `needs` is for dependencies narrower
than that — a commitment whose phase must not precede another's — and there is
none here. The five phases are a chain, not a graph, and no pair is a candidate
for parallel execution: PHASE-03 and PHASE-04 both write
`src/commands/commands.lisp`.
