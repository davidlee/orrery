# Notes SL-040: Pointer drags on umbriel's model (RFC-007), as a prototype

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Research before the rescope (2026-12-18)

Read for R6, still the terrain for RFC-007's build. Facts, with lines, are in the
scope (`slice-040.md` § Context) and `RFC-007` § Context. Two not recorded there:

- `hit-tile` (`src/model/plan.lisp:1347`) takes floating hits before tiles, topmost
  first; no helper hit-tests one floating entry alone.
- An open floating container has no bar of its own (a container gets no title,
  `ordinary-title-request`, `src/model/plan.lisp:612`); only a folded one has a strip
  whose subject is the container.

## Design triage (2026-12-18, run dr-01a287cb)

Evidence: `research/research.md` (X-1..X-7 cross-thread findings).

- Open questions: the run's inq-1..inq-12 (`doctrine design tree SL-040`).
- Risks: two collections written by one drop (X-2); liveness of a drag that writes
  only at the drop (X-6); the `:swap` switches spread across model, WM and chrome (X-7);
  RSK-012 under the mid-move `Super+Right`.
- Assumptions: an Alt change mid-op reaches the WM in its own manage sequence with an
  `op_delta` (river source read, research § River question); a move within a cell keeps
  focus history (occurrence = cell × window, inferred).
- Shaping choices proposed: the drop as a pure `(tree floating) → (tree floating)`
  function stored by `store-collections`; one proposal value for hint and drop.
- Constraining governance: ADR-003, ADR-004, ADR-005, DEC-024, DEC-025, DEC-120,
  DEC-126..128, DEC-332, DEC-333, DEC-339, DEC-055, RFC-003 R7, REQ-069, REQ-016,
  POL-001, POL-002, STD-001..005.
- Drift: REQ-069's cursor criterion vs SL-040's Non-Goals (inq-9).

## Sufficiency review (2026-12-18, rev 26 → 27)

A fresh critical review of the inquiry found three gaps, reopened as inq-14 (where
the proposal is computed; DEC-375's check is vacuous because `op_delta` and
`op_release` share a sequence), inq-15 (`tile-drag-p` for a `:move`, strip motion),
inq-16 (`:float` and swap boxes vs REQ-016 criterion 4). DEC-372, DEC-376 and DEC-378
amended in place (see each record's "Amended" sentence). For drafting, not questions:

- Match ITEM, and proposal targets, with `same-item-p` (container id), not `eq`:
  other edits rebuild containers, and DEC-375 lets them through.
- Say what the hint draws when the item has no rect in the evaluated plan (e.g. a
  hidden tab after focus moves mid-drag).
- Refuted in the review: carrying out of a pad or pin tier (within one cell covers
  it); multi-seat (one drag per WM, Alt watched per dragging seat).

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · design run dr-01a287cb at drafting (rev 31), sufficiency accepted after the review reopened inq-14..16 · 9a9cdb6d

### Produced
- RFC-007 (resolved) and `rfc-007-prior-art.md`
- REV-045 (done): PRD-001 FR-024 = REQ-069 (new); REQ-016 criterion 2; section 6
- IMP-184 (scrolling-strip drags, split out); IMP-185 (feel half, split out); IDE-036
  note (copy and detach)
- IMP-093: R6, DEC-352's press, the folded-bar drag moved to RFC-007
- Design run decisions: DEC-368, DEC-371, DEC-372, DEC-374..379, DEC-381, DEC-384; reopened at rev 27: DEC-387, DEC-389, DEC-390 (DEC-372, DEC-376, DEC-378 amended)
- `research/research.md` (gitignored; raw threads in `research/raw/`)

### Learned
- river: `modifiers_update` reaches the WM mid-op; a matching pointer binding fires
  during an op without ending it; the WM sets the cursor during an op (cited in
  RFC-007 Q2, Q6, Q9b)
- river: a watched modifier change starts its own manage sequence with an `op_delta`
  (research § River question); RSK-012 confirmed in current source (its body, update
  2026-12-18)

### Open
- Drafting design.md (run at drafting, rev 31); drafting-only items in § Sufficiency
  review; DEC-372 reads with DEC-387 and DEC-390, which replace parts of it
- inq-12's reconcile list gains DEC-387 (revises DEC-372, DEC-375), DEC-389 (revises
  DEC-339, DEC-371's tile-drag-p), DEC-390 (revises DEC-372's :float box)
- Per-slice, carried by the run as non-durable dispositions: inq-11 (test plan),
  inq-12 (records to revise on landing)
- RSK-012: the `Super+MouseLeft` binding's race (DEC-010 question)
- REQ-069 cursor criterion pending (DEC-368, IMP-066)
