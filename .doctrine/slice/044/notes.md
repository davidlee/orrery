# SL-044 notes

## Design (2026-12-21)

Run `dr-01a295ba…`, review pass RV-268. Five questions, all ruled by the user
one at a time; DEC-392 holds the ruling. Research restamped first: the one
drift was the reach non-goal line that research itself prompted.

### Further review passes

None proposed beyond the user's section review. What one would probe, and why
it is cheap to skip:

- The five new `tree-move` rows: each expected tree was traced by hand through
  step → climb → wrap against `direction.lisp`; the suite settles them in
  phase 1, red first.
- `reach-step`'s substitution `(axis-step +tab-bar-axis+ side)` for
  `(member side '(:left :right))`: equal on all four sides by `axis-step`'s
  definition (`src/model/side.lisp:7-14`); the DEC-391 tests cover it.
- `entry-along` is an extraction from `default-entry`; existing entry rows
  (share-h/share-v enter, overlay enter) cover the default path.

No design-level alternative is left open: the risks are in code, and red/green
tests catch them sooner than an adversarial read.

### Shared working copy

CHR-050 (split `wm/pads.lisp`) is in flight in the same working copy and
changes `orrery.asd`, `src/packages.lisp`, `src/commands/` and `src/wm/`.
SL-044 touches none of these; commit by explicit path.

## Plan and PHASE-01 (2026-12-21)

Single-phase plan (no commitment ledger). PHASE-01 done in-tree, TDD:

- Red exactly as planned: the `b :top` flip and the first four new worked
  rows; the entry-across and container-tab rows (RV-268 F-2) pinned today's
  behaviour and passed throughout.
- Green: `+tab-bar-axis+` (chrome.lisp), `entry-along` (default-entry calls
  it), `tabbed-step`/`tabbed-entry` in a new `;;; tabbed` section of
  direction.lisp, traits in builtin-rules.lisp; reach-step reads the constant.
- Placement differs from design sec-3's "after accordion-step":
  accordion-step sits inside the master-stack section, so the handlers got
  their own section before `;;; The edit`. Placement only.
- No test outside t/direction.lisp needed changing (the plan's risk did not
  materialise).
- Gates: `just gate` 26170/26170, lint 0; integration 196 tests / 1318
  checks; perturb all pass. `verify-vt` VT-1..3 PASS.
- Config: join.lisp's tabbed block removed, its header table cell annotated
  "built in since SL-044, DEC-392"; compiles clean in a fresh image. Live
  session not reloaded.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-21 · closed · npntqzmw

### Produced
- Design locked — run dr-01a295ba, design.md sec-1..sec-5; review RV-268 (two pi reviewers, F-1..F-10)
- minted: DEC-392 — tab bar is tabbed's axis for move and entry, rule-axis stays nil; amends DEC-039
- minted: ISS-060 — accordion slot-taking on main though ISS-036 records it reverted and unruled
- scope (slice-044.md) updated to the design; selectors recorded as design-target
- plan.toml/plan.md — single phase; PHASE-01 completed
- code: ztrrmslr feat(SL-044) — chrome, direction, builtin-rules, neighbour, t/direction
- config: ~/.config/orrery/join.lisp tabbed prototype retired
- audit: RV-269 concluded, F-1..F-4 terminal; Reconciliation Brief written
- reconcile: REV-049 done (SPEC-002); notes on DEC-039, DEC-024, ISS-036, IMP-162, IMP-032

### Learned
- mem.pattern.orrery.check-config-file-compiles
- mem.fact.doctrine.post-phase-commit-outside-delta
- mem.fact.jj.bookmark-revert-relands — moving bookmarks back does not revert a change that later work builds on

### Open
- done: accordion-step moved to its own section in direction.lisp (refactor, no behaviour change)
- ISS-060 — accordion: slot or enter; needs the user's ruling (outside SL-044)
- IMP-162 (origin) stays started: SL-044 promoted only its tabbed part; D2 (overlay) and move/join remain
