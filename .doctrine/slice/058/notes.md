# Notes SL-058: Multiple outputs: a layout for each output, and windows and focus that cross them

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-31 · design, exploring (0f4906ee)

### Produced
- SL-058 scoped, and its design run opened with 15 questions
- research/research.md (gitignored), with raw threads beside it
- minted: IMP-276, dragging a window to another output

### Learned
- research.md § River and argen: disabling an output sends `removed`; what each clip box cuts

### Open
- DEC-517 to DEC-523: ruled, and provisional where they say so
- ASM-004: a second output ends it
- Where a pad shows, and the proposals for the draft, below

## Governing rules, confirmed by the user 2026-12-31

ADR-002 to ADR-006, POL-001, POL-002, STD-001 to STD-005, PRD-001 (REQ-008, REQ-018; REQ-069
still refuses a drop onto another output), DEC-095, DEC-194, DEC-226, DEC-517 to DEC-519.

To amend at reconcile, so not binding as written: DEC-093, DEC-288, DEC-317, ASM-004, SPEC-001,
SPEC-003, SPEC-004, SPEC-010. Also, for hold (agreed): ADR-005 "Every output shows its cell of
that context", and PRD-001 where a switch applies "on every output". Exactly one context stays
current; a held output shows another without making it current.

## Question map, reviewed by the user 2026-12-31

The defaults are agreed, except the pad's: DEC-520 (direction crosses outputs), DEC-521 (pinned
window), DEC-522 (window two shown cells hold), DEC-523 (hiding floats), and a note on DEC-519
(embed title).

Not agreed: where a pad shows (`inq-7`). The user is "not sure about pads". The offer was one
output at a time, with a toggle on another output moving it there. Take it up after `inq-3`,
which decides where such state is kept. The keys (`inq-14`) are the user's to choose.

## Proposals for the draft, not reviewed

- **Identity (`inq-1`).** The `wl_output` description without its trailing port, so that a
  layout survives a change of socket. The connector name where there is no description, or
  where two outputs give the same one. Told to the user as a plan; the fallback was not.
- **Clipping (`inq-10`).** `set_clip_box` cuts rings and shadows at the output's edge. Chrome
  drawn on shell surfaces is not clipped by river, so orrery must cut it.
- **Tests (`inq-15`).** Remove an output by disabling it through river's output management.
  No tool for it is in the dev shell yet (`wlr-randr` is not), and this has not been run.
