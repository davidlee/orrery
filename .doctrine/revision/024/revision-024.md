# REV REV-024 — reconcile SL-019

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-019 (centred master-stack) gave master-stack three columns and a
`:left-max` cap, made params per-rule entries, added a `mirror` trait and a
`(:replace CHILDREN ENTRY)` step answer. Accepted governance still describes
flat params, a two-column master-stack and the old trait and answer lists.
The changes follow SL-019 design.md § For reconcile (not decided here). RV-092's
brief listed no governance items; the user chose to reconcile the design's list
in this pass (2026-12-08, reply "a"). User approval of the texts below:
"approved", 2026-12-08.

## Proposed texts

### ADR-004 (modify, manual)

- **A1, §1**, after "the cell gives one to each container that lacks one
  (DEC-084, DEC-087).", add: "`params` holds one entry per rule the
  container has used, keyed by the rule's name. A rule reads and writes only
  its own entry, so a rule change loses no params (DEC-206, DEC-207)."
- **A2, §2 traits**, before the `reserve` bullet, add: "`mirror`, a
  function name or nil: the container mirrored. The default reverses the
  children (DEC-161); a rule may define its own (DEC-209);"
- **A3, §2**, "`master-stack` has two axes, so it declares none and names
  all four handlers; its master's edge moves the `:ratio` divider." →
  "`master-stack` places three columns: a left stack, the master and a right
  stack. Its `:left-max` param caps the left stack, so one number gives
  master-left, centred and master-right (REQ-009). It has no single axis, so
  it declares none; it names all four handlers and its mirror. An edge that
  faces the master moves the `:ratio` divider, both dividers at once when
  centred."

### SPEC-002 (modify, manual)

- **S1, § The layout tree**: "and a property list of rule settings called
  params." → "and its params: one property list of settings per rule the
  container has used, keyed by the rule's name as a keyword (DEC-206,
  DEC-207). A rule, its reserve function and its handlers see only the
  current rule's entry, read by `rule-params` and written by
  `container-with-rule-params`." And "The container constructor copies its
  params and children lists." → "The container constructor copies its
  params two levels deep (the outer list and each entry) and its children
  list."
- **S2, § Rule traits and handlers**: "Traits can also name custom handlers
  and a reserve function." → "Traits can also name custom handlers, a
  mirror function and a reserve function."
- **S3, handler table, `step` row**, append: "`(:replace CHILDREN ENTRY)`
  reorders the container: CHILDREN are its children in a new order and
  ENTRY, which may be nil, is the rule's new params entry (DEC-205).
  `tree-move` builds the container itself and signals an error unless
  CHILDREN are the container's children, each once."
- **S4, built-in rule table, `master-stack` row** → "Three columns: a left
  stack, the master, a right stack. `:left-max` (default 0) caps how many
  stack children sit left of the master; `:all` puts all of them there. The
  master takes `:ratio` of the width (default 1/2); the side columns share
  the rest equally, and each shares its height by weight. A lone child fills
  the rect."
- **S5, master-stack paragraph** → "`master-stack` supplies all four
  handlers and a mirror, written once over its columns. A column window's
  step towards the master swaps with it; the master's step towards a column
  swaps with that column's entry predecessor. A step off the top or bottom
  of a side column hops to the same end of the other column when that
  column holds a window and its own holds two, answering `(:replace …)`
  with the new order and cap. Entry, and beside the master, put a newcomer
  at the top of the column on its side if that column will exist once it is
  in; otherwise the newcomer becomes the master. Its edge handler moves the
  divider (both dividers when centred) or trades height inside a column
  (DEC-022, DEC-024). Its mirror swaps the columns and keeps the master
  (DEC-209). An edge move on an `overlay` or `tabbed` child can pass
  through to the parent."
- **S6, § Tree edits table**:
  - `tree-insert` positions gain `(:first-in window)`: the first child of
    the window's container (the `:first-in-focused` new-window policy).
  - The `container-rotated, container-mirrored, container-equalised` row
    gains: "`rule-mirrored` mirrors as the container's rule says: its
    `mirror` trait, else `container-mirrored`."
  - `tree-set-rule, tree-set-param`: "Set the container's rule symbol or a
    param. A rule change carries the params and children into
    normalisation." → "Set the container's rule symbol, or a param in the
    current rule's entry. A rule change keeps every rule's entry, so a rule
    finds its params intact when the container returns to it."
  - New row `left-max-adjusted`: "A master-stack with its visible left
    count moved by a delta, clamped to the stack and stored as `:left-max`
    (`:all` at the top); the container itself when the count does not move.
    The `adjust-left-max` command applies it to the nearest master-stack at
    or above the selection's container (DEC-208)."

### REQ-035 (modify, manual)

- **R1**, new acceptance criterion: "A step answer `(:replace CHILDREN
  ENTRY)` is accepted only when CHILDREN are the container's children, each
  once; tree-move builds the container from them and ENTRY, keeping its id,
  its rule and its other rules' entries." Statement unchanged.

### REQ-009 (status in-progress → active, auto)

All three criteria have named tests (SL-019 design § Evidence that changes);
`doctrine slice verify-vt 19` passes every VT criterion (RV-092 Synthesis).

## Outside this REV (same approval)

Knowledge and backlog records are not REV targets (REV-021 precedent). Dated
notes, "2026-12-08, SL-019 reconcile":

- **CPT-002**: params are one entry per rule, keyed by rule name (DEC-206).
- **CPT-003**: traits gain `mirror` (DEC-209); master-stack's divider is over
  three columns, `:left-max` caps the left one.
- **DEC-024**: the step answer vocabulary gains `(:replace CHILDREN ENTRY)`
  (DEC-205). The master-stack line ("stays flat, one master, no new params")
  is superseded: three columns and `:left-max`; SL-019 design § Handlers
  holds the handler tables.
- **DEC-028**: master-stack's nil cases are per column (SL-019 design § Moving
  an edge). Answering the container itself stays move-edge's only;
  `(:replace …)` is a step answer.
- **DEC-017**: master-stack's divider edges are the ones facing the master;
  when centred one move shifts both dividers.
- **DEC-011**: `shape-mode` binds `period` / `comma` to `adjust-left-max`
  +1 / −1.
- **DEC-073**: `adjust-left-max` is an exception (DEC-208): it acts on the
  nearest master-stack at or above the selection's container.
- **DEC-161**: amended by DEC-209: `mirror` applies `rule-mirrored`;
  master-stack's mirror swaps its columns and keeps the master, so mirror is
  now a route to master-right.
- **SL-017 design.md**: notes at `+restart-state-format+` (now 2), at the
  params clause of the decoder's checks (entries are nested; filtered per
  param inside an entry) and at the `new-window-policy` type (gains
  `:first-in-focused`).
- **Backlog**: CHR-024 → done (`the-first-in-focused-policy-survives-a-restart`);
  IMP-023 → done; IMP-080 → done; IMP-026: note that F-21 is absorbed by
  SL-019.

## Reconcile narrative

Landed 2026-12-08, as proposed above, except where noted.

- **ADR-004** (modify, manual): A1, A2, A3 landed.
- **SPEC-002** (modify, manual): S1–S6 landed.
- **REQ-035** (modify, manual): R1 landed as a sixth acceptance criterion.
- **REQ-009** (status in-progress → active): auto-landed by `revision apply`
  (rec 008).
- Outside the REV: the notes on CPT-002, CPT-003, DEC-011, DEC-017, DEC-024,
  DEC-028, DEC-073 and DEC-161 landed. The three SL-017 design.md notes
  landed. CHR-024, IMP-023 and IMP-080 are resolved · done, each with a
  note.
- **Variance — IMP-026:** the proposal said F-21 was absorbed. On checking,
  only half of it is: master-stack places through `split-weighted`, but the
  axis rect accessors (`rect-span`) are not built. The note says this, and
  IMP-026 stays open.
