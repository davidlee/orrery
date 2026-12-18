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

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · design run dr-01a287cb inquiring complete (rev 26), sufficiency not yet accepted · b5c998a9

### Produced
- RFC-007 (resolved) and `rfc-007-prior-art.md`
- REV-045 (done): PRD-001 FR-024 = REQ-069 (new); REQ-016 criterion 2; section 6
- IMP-184 (scrolling-strip drags, split out); IMP-185 (feel half, split out); IDE-036
  note (copy and detach)
- IMP-093: R6, DEC-352's press, the folded-bar drag moved to RFC-007
- Design run decisions: DEC-368, DEC-371, DEC-372, DEC-374..379, DEC-381, DEC-384
- `research/research.md` (gitignored; raw threads in `research/raw/`)

### Learned
- river: `modifiers_update` reaches the WM mid-op; a matching pointer binding fires
  during an op without ending it; the WM sets the cursor during an op (cited in
  RFC-007 Q2, Q6, Q9b)
- river: a watched modifier change starts its own manage sequence with an `op_delta`
  (research § River question); RSK-012 confirmed in current source (its body, update
  2026-12-18)

### Open
- Sufficiency of the inquiry: not yet accepted by the user (fresh critical review
  requested)
- Per-slice, carried by the run as non-durable dispositions: inq-11 (test plan),
  inq-12 (records to revise on landing)
- RSK-012: the `Super+MouseLeft` binding's race (DEC-010 question)
- REQ-069 cursor criterion pending (DEC-368, IMP-066)
