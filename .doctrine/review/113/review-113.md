# Review RV-113 — reconciliation of SL-024

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

An audit of SL-024 against its design, its plan and its own governance
obligations. The slice claims to be implemented: eight phases, all green at
their boundaries, gates green on the current tree, and a fresh shape — rings
raised as screen chrome (DEC-242) — landed in PHASE-08.

### What was held the slice to

1. **Design conformance.** Every section of `design.md` (revisions 70, 76, 77,
   and PHASE-08's DEC-242) against the code, judged from observed behaviour,
   not from the suite's say-so.
2. **Criterion coverage.** The plan's exit and verification rows, and the
   commitment ledger's `satisfied_by` graph, against what the phases actually
   did. Two `verify-vt` rows are red; the ledger's last extraction predates two
   design revisions and two phases.
3. **Governance.** The design's §7 requires ADR-004, SPEC-001, SPEC-002,
   SPEC-003 and PRD-002 revised "with the slice so the new published plan and
   chrome contracts are authoritative together". Commitment C-48 is `deferred`
   with exactly that note. Nothing has been revised.
4. **Conformance registry.** Delivered, undeclared and over-forecast paths
   against `slice-024.toml`'s selectors, and the source-delta boundaries they
   are judged by.

### Evidence taken

Gates, run by the seat on the current working copy:

| check | result |
| --- | --- |
| `doctrine check gate` | unit suite green, lint 0 warnings (POL-001) |
| `doctrine slice verify-vt 24` | 33/35 PASS; PHASE-02/VT-2 and PHASE-07/VT-5 FAIL |

Observations read straight from the model, not from assertions (an accordion
`(a b c)` focused on `b`; a tabbed root under a shown maximised zoom; an
accordion whose folded child is a `share-v` container):

- Rings are `(:screen x y)` chrome items, four per shown item, raised after
  every bar and before every float. A folded strip's ring is live while its
  client is hidden — DEC-242's whole point, now witnessed.
- The ring band of an item does paint over the rows of the bar below it: `b`'s
  top ring occupies rows 18–20 of `a`'s strip. The give-way relation still cuts
  a ring's top against a bar outside its item.
- **`ring-strips` publishes rings for placements the picture does not show.** A
  shown maximised zoom leaves `a` hidden with a 316×196 rect; `plan-item-rects`
  says the picture shows `b` alone, yet `a` gets four ring strips at screen
  positions. As decorations these were harmless (river took them off screen
  with the window); as screen chrome they are painted over the zoom. The same
  predicate gap duplicates four surfaces per inactive tab.
- A folded *container*'s strip is a visible bar whose subject is the container,
  so no window carries it: `plan-item-rects` names only the open child, and
  directional focus cannot land on the strip. Clicking it works.

### Where the bodies were

- The registry of "what the picture shows" has two definitions —
  `plan-item-rects` and `ring-strips` — that agreed while rings were
  decorations and disagree now that they are chrome. That is the one defect
  here with a visible consequence.
- The slice's authored bookkeeping (plan.md's phase table, the commitment
  ledger, the orchestration sketch) stopped at revision 70 / six phases.
- Two plan criteria name keywords or states the plan itself, or a decision,
  forbids; the behaviour they mean is pinned under other names.
- The governance half of the design was always going to land at reconcile. It
  has not landed yet, and reconcile is the only place it can.

### Dispositions and surfaces

Every finding ends `verified` on this ledger. What reconcile writes:

- **design.md (direct edit, per-slice):** the ring is screen chrome with an
  empty input region; it frames the *shown* item, and a placement the picture
  does not show has neither item nor ring; the raise order is bars, then rings,
  then floats; the give-way row no longer claims an equal-subject cut among
  tiled bars; the tab separator's colour is named or declared free; §7's impact
  table drops `src/model/resize.lisp`.
- **Governance (REV):** ADR-004's plan representation and ring ownership,
  SPEC-002's rule/plan/style contracts and its five-rule list, SPEC-001's
  render description, PRD-002's chrome terms, SPEC-003's extension points.
- **Knowledge:** settle QUE-014 against DEC-242; correct the memory that still
  teaches rings are decorations; mint the backlog item for a folded container's
  strip; conclude RV-111.
- **Registry:** `doctrine slice selector rm` for three over-forecast paths, and
  the two degenerate boundaries rewritten so the deltas attribute the code
  their commits actually changed.

## Visual repair follow-up

The user confirmed three defects in live crops after the initial audit.
F-13 through F-15 track a covered title seam, a broken lower corner and the
missing outer two rows of the focus ring. Each case reproduced before the fix
under headless River with the same RGB values in the contested rows.

The repair in `b72ffd2c` uses shown plan items for rings. Unfocused tiled
ring paint stops at the focused item, and the focused tiled ring sits above
the other tiled rings. The focus frame paints the configured 1px inner border
along the client perimeter. The focus ring retains its position immediately
outside that border. Layout and focus calculations do not move the item.

For reconciliation, update design sec-02 and the render description to record
focused tiled ring priority, clipping against the focused item, and the inner
border continuing from title to client. Give-way still applies to unfocused
rings and the existing float case. Include `t/zoom.lisp` in path attribution
for F-1's fullscreen visibility witness.

### Shared tabs and both stack edges

The next desktop screenshots clarified F-16 and exposed F-17. In b8069f21
a shared bar that directly titles a full tab pane becomes part of that pane's
frame. Its client fills the space below the bar. Hidden direct panes keep
equal proposals. A shared bar over a split gives no individual descendant a
frame spanning the split.

For reconciliation, record the shared pane rule in design sec-02 and its
test expectations. Unfocused tiled rings render below bars and still show
outside the stack. The focused tiled ring renders above bars. Both vertical
edges of a bar continue through the last row when the following bar supplies
the seam. Record the same draw order in the governing render description.

The user confirmed the promoted b8069f21 desktop rendering looks good after
reload. The desktop confirmation closes the visual replay for F-13 through
F-17.
