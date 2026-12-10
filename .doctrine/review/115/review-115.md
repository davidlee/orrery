# Review RV-115 — design of SL-025

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

### Pre-reading (all read end to end, 2026-12-10)

- Design: `.doctrine/slice/025/design.md` (547 lines, sec-01..sec-06).
- Scope: `.doctrine/slice/025/slice-025.md`; research: `research/research.md`
  with the hit lists in `research/raw/`.
- Records: DEC-244..DEC-248; ADR-001..ADR-005; POL-001, POL-002;
  STD-001..STD-003; REQ-036; RFC-003 §2.1, §2.4, §2.6, §3; PRD-003;
  DEC-032, DEC-095 (with its 2026-12-07 widening note), DEC-247, DEC-248.
- Source: `src/wm/context.lisp`, `src/commands/commands.lisp`,
  `src/wm/wm.lisp`, `src/wm/seat.lisp`, `src/wm/drag.lisp`, `src/wm/cell.lisp`,
  `src/model/focus-history.lisp`, `src/packages.lisp`, `t/fixtures/wm.lisp`.
- Counts re-taken rather than trusted: 35 word-boundary occurrences in `src/`,
  34 after the definition, 31 uses (10 showing / 21 presented); 24 test files;
  five `plan-inputs`/`fresh-plan` default reads; ten guard sites.

### What this pass is probing

1. **Whether every row is true of the tree.** The site-by-site table, the
   guard table, the reads-by-default table and the code-impact table are the
   design's whole content; a single misread row is a wrong instruction to a
   phase. Verified line by line against `src/`.
2. **Whether the guard has one home.** DEC-245 says the NIL guard belongs in
   one place; the design says that twice in prose and then tabulates ten
   per-site guards. Where the guard actually lands decides whether NIL can
   reach a struct accessor at all.
3. **Whether the new tests can fail.** DEC-247's whole verification case rests
   on two-cell behaviour tests. A test whose named observables cannot move is
   worse than no test: it certifies nothing and reads as coverage.
4. **Whether the source claims hold.** `cell-holds-window-p` is documented safe
   in `publish-state` and manage cleanup; `floating-box` ignores its CELL
   argument; `move` and `focus-sibling` do read `(current-cell)`. Each of these
   contradicts a load-bearing sentence in sec-02 or sec-04.
5. **Whether the binding records were applied, not cited.** DEC-244's
   file-level split, DEC-095's pre-widening form, CHR-033's stated scope,
   RFC-003 §2.1's handling of `press-strip`.

### Where the bodies are (found)

- `showing-cell`'s docstring caution inverts `cell-holds-window-p`'s own
  documented purpose (`src/wm/cell.lisp:168-176`).
- `write-float-box` with a NIL cell is not a type error: it writes the window's
  box with the presented cell's area (`src/wm/wm.lisp:512-519`;
  `floating-box` declares CELL ignored at `:31-40`). The design's stated reason
  for guarding it, and its new test's observables, both inherit that error.
- `edit-float-box`'s guard test as specified compares the cell's floating list
  and tree, neither of which the write path can touch.
- `float-focused-p`'s six callers are not the shape sec-04 describes: `move`
  (`:544`) and `focus-sibling` (`:268`) resolve their own cell and then act on
  the selection, which the design itself files as "Two cells in one command".
- `focused-neighbour` (`src/commands/commands.lisp:520`) is a sixth default read
  of the presented cell, missing from the table that claims to record them all.
- README.md names `current-cell` twice, including the module map; CHR-033 is
  scoped to `src/` and `t/` only.

### Pass 2 — revision 50 (formal adversarial re-pass)

The first pass closed at revision 33 with thirteen findings, all answered
`fix-now`. This pass re-read the design at revision 50 (six sections, the 10/21
split) with the two questions the first pass could not ask.

1. **Did each answer land, and in every place the finding named?** Checked one by
   one against the current text, the tree and the amended records. Two did not:
   `edit-float-box`'s guard test (F-3 — the row is unchanged, verbatim) and
   `arrange`'s citation (F-12 — still the `let*`, not the read at `:572`, and
   the answer's rebuttal is false). The rest landed as stated: F-1 in sec-02,
   sec-04 and DEC-245's note; F-2 in sec-04; F-4's replacement sentence; F-5's
   scoped cost claim; F-6's removed caution; F-7's sixth row in both places;
   F-8's sixth question value and `move`'s row; F-9's README row and CHR-033's
   widened body; F-10's DEC-244 note; F-11's two diagram edges; F-13's widened
   DEC-095 quotation.
2. **What does the revision now say that nobody has checked?** A binding
   artefact names the retired symbol with no owner (F-14); one table row's asked
   window contradicts the row's own reason (F-15); the design never states that
   `carry-item`'s membership test survives (F-16); the scope's count is now the
   design's count minus one (F-17); and CHR-033's title did not follow its
   widened body (F-18).

Counts re-taken, not trusted: 35 word-boundary occurrences under `src/` (31
uses: 10 showing, 21 presented), 24 test files, six defaulted reads, ten
resolver sites with nine NIL guards. All match the design. The fixtures the
verification section leans on exist — `render-shows-the-shared-window-and-hides-the-outgoing-contexts-own`
(`t/context.lisp:272`, a window held by both contexts) and
`a-click-on-a-window-of-another-cell-changes-nothing` (`t/seat.lisp:1441`) — and
`cell.lisp` precedes `context.lisp` in `orrery.asd`, so the resolver's new
callee raises no forward reference for POL-001.
