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
- DEC-517, DEC-518, DEC-519: ruled, and provisional where they say so
- ASM-004: a second output ends it
- The two sections below

## Asked, not yet agreed (2026-12-31)

The user was asked to agree to the governing rules and to the question map with these
defaults. The reply was about something else, so neither act is recorded on the run.

Rules put forward: ADR-002 to ADR-006, POL-001, POL-002, DEC-517 to DEC-519.

Defaults, each to be one rule that is cheap to change:

- Directional focus and directional moves cross to the next output, by position (`inq-6`).
- A pad shows on one output at a time; toggling it on another moves it there (`inq-7`).
- A pinned window stays on the output where it was pinned (`inq-8`).
- A window that two shown cells hold shows on the output used last, since river gives it one
  position (`inq-9`).
- Hiding floats covers the context on every output, as the flag does today (`inq-12`).
- An embed's title reads `X · DP-3`, and leaves the output out while one is connected.

The user has raised no objection to the first four, except to ask how focus knows where the
screens are (answered in OQ-3). The other two are new. Keys for focusing an output, sending a
window to it and hold are the user's to choose (`inq-14`).

## Proposals for the draft, not reviewed

- **Identity (`inq-1`).** The `wl_output` description without its trailing port, so that a
  layout survives a change of socket. The connector name where there is no description, or
  where two outputs give the same one. Told to the user as a plan; the fallback was not.
- **Clipping (`inq-10`).** `set_clip_box` cuts rings and shadows at the output's edge. Chrome
  drawn on shell surfaces is not clipped by river, so orrery must cut it.
- **Tests (`inq-15`).** Remove an output by disabling it through river's output management.
  No tool for it is in the dev shell yet (`wlr-randr` is not), and this has not been run.
