# RSK-008: Requests after stop from other threads and the end-by-river test fixture

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the SL-006 PHASE-05 review (Opus, 2026-12-05). Both predate PHASE-05;
the two-phase stop does not widen them.

1. **`request-manage` from other threads after `stop`.** A thread outside the
   WM thread can still send `manage_dirty` after `stop` until the gate closes.
   River 0.5.2 makes the manager inert at `stop` (WindowManager.zig :168-171),
   so the request is ignored, but it is still a request sent after `stop`
   (ISS-005 class). Close the gate when `stop` is sent, not at teardown.
2. **`end-by-river` (`t/shutdown.lisp:33`) sends `stop` mid-sequence**,
   bypassing `end-session`, so the ordinary steps still run after its `stop`.
   `start-settled` works around it. The fixture should stop through
   `end-session`, or document why it does not.
