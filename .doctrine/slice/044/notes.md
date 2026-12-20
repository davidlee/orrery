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

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-21 · design locked · 90cae81fa0b8

### Produced
- Design locked — run dr-01a295ba, design.md sec-1..sec-5; review RV-268 (two pi reviewers, F-1..F-10)
- minted: DEC-392 — tab bar is tabbed's axis for move and entry, rule-axis stays nil; amends DEC-039
- minted: ISS-060 — accordion slot-taking on main though ISS-036 records it reverted and unruled
- scope (slice-044.md) updated to the design; selectors recorded as design-target

### Learned
- mem.fact.jj.bookmark-revert-relands — moving bookmarks back does not revert a change that later work builds on

### Open
- ISS-060 — accordion: slot or enter; needs the user's ruling (outside SL-044)
- reconcile owes: DEC-039, DEC-024, IMP-162, ISS-036, IMP-032 notes; SPEC-002 REV (design § Records and follow-ups)
