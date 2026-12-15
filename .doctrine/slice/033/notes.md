# Notes SL-033: Event stream: external programs subscribe to WM events over the control socket

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design review: another pass is needed

User, 2026-12-15: one more pass before acceptance, because the last one did not
come up clean. Verifying the repairs still turned up about a dozen small defects
in the new text, and their fixes were checked only by the session that asked for
them. No pass has yet read the current text and found nothing.

What the next pass should probe:

- **The text no independent reviewer has seen** (the second set of repairs):
  Delivery > Subscribing (failure path), the subscriber thread's exit, Stopping
  steps 1 and 4 and the live-WM paragraph; the three cases with no snapshot; the
  list of silent changes and the paragraph after it; the server row of the
  Verification table.
- **The hand-over as a whole:** a thread started while the server's lock is held;
  a stop during `call-in-wm`; overflow before the thread's first take; who removes
  the state subscriber on each path.
- **River facts taken on trust:** that `session_locked` and `session_unlocked`
  arrive before the `manage_start` of their sequence (`WindowManager.zig` or its
  equivalent), and how `checkExclusiveFocus` (`LayerShell.zig`) schedules
  `focus_exclusive`. No reviewer was given either file.
- **SBCL facts taken on trust:** a write deadline on a non-blocking socket stream,
  and `close` with `:abort` on a stream with output still buffered.
- **Size.** The repairs made the design about a third longer. Is there a simpler
  mechanism that removes failure paths, instead of describing them? No reviewer
  was asked this.

Reading cannot settle the thread timing, or the keyboard fact in a live session
(ISS-039). Those stay with the delivery phase's server tests and the check by hand.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-15 · design review, before the further pass · 1ee98542

### Produced

DEC-305, ISS-039

### Learned

### Open

ISS-039
