# Notes SL-031: A seat selection names its window or container by id, and keeps today's lifetime

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design triage (2026-12-13, exploring)

Sources: `research/research.md` (round 1 and the identity audit); a full read
of `src/model/selection.lisp`.

### The central observation

While the `eq` tree guard passes, the tree is the same value, so a level and
an id name the same item. The two representations differ only at the edit
transitions: the four re-finders and `selection-in-tree`. That is where this
slice's work is, together with the comparison taxonomy.

### Open questions (become inquiries)

1. Representation: what the stored selection holds in place of LEVELS. Window
   at level 0, a container id above. One `item` slot, or a window slot plus an
   optional container id?
2. Fresh containers: group and wrap make a container with no id. The ids are
   minted only when the cell stores the tree (`edited-tree`,
   `src/wm/cell.lisp:122`), and stamping copies the containers on the path to
   the root. So a pure edit cannot name its new container by id. The position
   on the focus's lineage (the level) survives stamping, because stamping keeps
   the tree's shape. Is the level the transport across the stamp, converted to
   an id in `selection-in-tree`? Or does the pure layer return something else?
3. Resolver: the selected item is always on the focus's lineage. Is resolution
   "the container on the focus's lineage with this id", with no
   `find-container`?
4. Re-finding after an edit: one rule in place of four. Candidate: find the
   kept item in the new tree by identity, and if it has gone, take what
   replaced it. DEC-073 (collapse) lands on the replacement below;
   `selection-after-unwrap` lands on the nearest surviving ancestor above.
   Is that one rule or two? `arrived-selection` keeps its window-set search
   (DEC-214) and ends in the same constructor.
5. Comparison taxonomy: the identity predicate's name, home and nil-id rule.
   How `selection-of` splits (locate within one tree, find across versions).
   How version checks (`eq`) and within-tree locating (`eq`) are made
   explicit. User's question: is "locate a subtree within a larger tree" a
   named operation, or explicit at a few call sites? Count the 16 L sites by
   shape before answering.
6. Tests: the id-survival property over move, group, wrap and unwrap; the
   wrong-tree lookup; the two tests that read the representation
   (`t/selection.lisp:20-23`, `t/span.lisp:154`); a test where an edit
   rebuilds an item the old code found by `eq`.
7. Governance: what this revises (DEC-064, DEC-073's mechanism, DEC-214's
   "not by id", SPEC-002 § container edits through a selection), and which new
   decision records the representation.

### Risks

- Structural sharing is relied on implicitly (`kept-run`, `unwrap-containers`).
  Moving to identity removes the reliance, but a test must show the difference.
- SL-029 is in flight in `src/wm/` and `src/commands/`. Re-check before
  `/plan`.

### Assumptions

- Ids are unique across cells (DEC-085's single minter). Unverified.
- `stamp-ids` keeps shape: it adds ids and nothing else (✓ `tree.lisp:353`).

### Constraining governance

DEC-064 (private representation, one resolver), DEC-069 and DEC-083 (guards,
unchanged), DEC-073 (collapse lands on the replacement), DEC-176 (after a
movement verb, the same item), DEC-251 (extent stays), DEC-090 (ids by
`equal`), DEC-087 (id mechanics), DEC-245 (no cross-cell search), DEC-261
(the selection's cell), ADR-003 (pure L1), STD-002 and STD-003.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: <yyyy-mm-dd> · <PHASE-NN | stage> · <head-commit>

### Produced

### Learned

### Open
