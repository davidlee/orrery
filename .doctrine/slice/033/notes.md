# Notes SL-033: Event stream: external programs subscribe to WM events over the control socket

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design review: is another pass needed?

Not needed before planning. The last pass ended with no blocker or major finding.
Its final wording repairs were checked by reading only. A further pass would probe
what reading cannot settle:

- subscribing and stopping under real threads: a stop during `call-in-wm`, and a
  thread that ends at the moment stop reaches it;
- the keyboard fact in a live session: a lock with a launcher open, and the gap
  after an unlock (ISS-039);
- whether the installed river matches the sources that were read.

The first belongs in the server tests of the phase that builds delivery. The other
two belong in the check by hand.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-15 · design review · 1d991f57

### Produced

DEC-305, ISS-039

### Learned

### Open

ISS-039
