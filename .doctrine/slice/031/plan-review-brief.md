# SL-031 plan review — brief

Start in `/home/david/dev/orrery/.worktrees/sl-031`. This is a jj workspace;
use jj, not git, and never `git stash` or `git checkout`. Follow the
repository's Doctrine boot instructions. Then read:

```sh
doctrine library show lib:reference/commitment-ledger.md   # § Plan review is your mandate
doctrine library show lib:reference/review-ledger.md       # how to raise
doctrine show SL-031
doctrine review show RV-140      # raiser: commitments
doctrine review show RV-141      # raiser: sequencing
```

Subject, in `.doctrine/slice/031/`:

- `design.md`: locked, at run revision 49. It is the authority for every
  criterion.
- `plan.toml` and `plan.md`: six phases, committed at `1f55c0ad`.
- `commitment-ledger.toml`: 154 commitments, each quoting the design verbatim,
  with satisfaction sites and 38 proofs.

Supporting records: DEC-274 to DEC-277, ISS-037, and RV-136 (the design
review, concluded).

The workspace base is SL-029's committed tip (PHASE-06 done) merged with main.
SL-029 is still in flight in `.worktrees/sl-029`. Its PHASE-07 (the command
audit) is changing `src/commands/commands.lisp` now. Read code in this
workspace only.

## Mandate

You are a fresh reviewer, not the plan's author. Run both reviews of
§ Plan review, each on its own ledger:

- **RV-140 `commitments`.** Look for missed commitments (implicit ones
  especially), quote fidelity, and each criterion's wording against its quote
  (counts, names, sets, conditions). Check coverage and the `verdict`s.
- **RV-141 `sequencing`.** Check:
  - that phase order agrees with `needs`, and look for missed `needs`;
  - that entry criteria gate what later phases rely on;
  - that each phase can end green and is sized sensibly;
  - that each VT's `test_file` and `keywords` can be reached by the test
    that proves it.

Raise findings with `doctrine review raise` under each ledger's raiser label,
and record them on the ledger as you go. Leave `plan.toml`, the commitment
ledger, the design, source and lifecycle state untouched. The author repairs
and responds.

Quotient pi is authorised for bounded read-only reconnaissance
(`quotient help leash`). Verify any decisive result yourself.

## Where to press

These are the author's own soft spots. Treat them as claims to test, not
conclusions.

1. **PHASE-02's interim (EX-6).** The level-computing re-find code converts
   each level to the item at that place, for one phase, so behaviour is
   unchanged. No design commitment covers it. Is it sound on every path,
   `selection-after-unwrap`'s root branch and `selection-in-tree` included?
   Or does it change behaviour somewhere the suite won't see?
2. **PHASE-01 changes `tree-group` before anything uses its second value.**
   Does the token-then-rename change keep the first value identical for
   today's callers (`group-selection`, `tree-gather`) in every case,
   dissolution included?
3. **PHASE-04 as one unit.** It changes `tree-gather`'s return value and all
   four consumers of the gathered container. Is it too big? Is there a split
   that still ends green?
4. **PHASE-05 before PHASE-06.** The property comes before the stamping pair,
   so that PHASE-01 to PHASE-05 can run before SL-029 PHASE-07 lands. Does the
   property depend on `selection-in-tree` in any way? Its edits run in the
   model, never through a cell.
5. **Weak VTs.** Several VT rows are keyword floors on source files. Are any
   proofs inert, or do they stand in for behaviour that only a test can show?
6. **PHASE-06's entry criteria.** EN-1 requires SL-029 PHASE-07 to have
   landed, which is stronger than the design's re-check. Are EN-2's three
   checks the right ones, given SL-029's PHASE-04 hand-back? (The selection
   outline is drawn in the presented cell's tiles tier and reads the plan's
   tree. SL-029 is correcting that phase's reasoning, because a focus move
   voids the selection under DEC-083.)
7. **The selection-contract oracle (PHASE-05/EX-3..EX-5).** It must decide
   survival from structure and never call the code under test (RV-136 F-7).
   Do the criteria pin that down well enough for a worker to build it?

## Return

When both ledgers hold your findings, return a short summary for the author:
the findings per ledger by severity, which you checked by inspection, and
which you replayed against the code.
