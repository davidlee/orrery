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
- DEC-517 to DEC-530: ruled, and provisional where they say so
- ASM-004: a second output ends it
- The proposals for the draft, below

## Governing rules, confirmed by the user 2026-12-31

ADR-002 to ADR-006, POL-001, POL-002, STD-001 to STD-005, PRD-001 (REQ-008, REQ-018; REQ-069
still refuses a drop onto another output), DEC-095, DEC-194, DEC-226, DEC-517 to DEC-519.

To amend at reconcile, so not binding as written: DEC-093, DEC-288, DEC-317, ASM-004, SPEC-001,
SPEC-003, SPEC-004, SPEC-010. Also, for hold (agreed): ADR-005 "Every output shows its cell of
that context", and PRD-001 where a switch applies "on every output". Exactly one context stays
current: the one the focused output shows. The one following outputs share has its own name
(DEC-525, which corrects the wording first agreed).

## Question map, reviewed by the user 2026-12-31

The defaults are agreed, except the pad's: DEC-520 (direction crosses outputs), DEC-521 (pinned
window), DEC-522 (window two shown cells hold), DEC-523 (hiding floats), and a note on DEC-519
(embed title).

Pads were settled later, differently from the default: DEC-526 (a cell on each output, and
application pads travel). The keys (`inq-14`) are the user's to choose.

## Run on a headless river, 2026-12-31

orrery's session under river with `WLR_HEADLESS_OUTPUTS=2`, outputs switched with `wlr-randr`,
river traced with `WAYLAND_DEBUG=server`. (On orrery itself `WAYLAND_DEBUG` crashes the Lisp
Wayland binding: ISS-010.)

- `wlr-randr --output X --off` makes river send `river_output_v1.removed`; `--on` announces a new
  output. Both outputs can go. So the tests can remove an output (`inq-15`), with `wlr-randr` added
  to the dev shell.
- A manage sequence runs after the last output is removed.
- **At a hotplug, river announces the output and runs a whole manage sequence before it sends
  the `wl_output` event** (about 2 ms), and the name needs a bind after that. So orrery must leave
  an output out of the layout until it knows its identity, or windows are matched wrongly.
- Headless outputs are described as "Headless output 1", with no connector at the end.
- An output enabled again without a position was placed at the right of the row, not where it was.
- `foot` started with no output connected never appeared as a window, then or after an output
  returned. Its own reason was not looked at.

Not run: `set_clip_box` cutting rings and shadows (DEC-527), read in river's source only.
