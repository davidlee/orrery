# CHR-028: Integration suite over its 75 s budget after SL-017 and SL-018 headless cases

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

- SL-031 (2026-12-14, RV-155 F-6): 86.5 s on the landed tip `2fb3e366` (86.8 s at SL-031 PHASE-06). SL-031 changed no integration test.

## Task: investigate a compositor simulator (user, 2026-12-16)

Find out whether a simulated river could stand in for the real one, so that most
headless tests need no compositor. Questions to answer:

- Where to cut: behind the request functions orrery calls, or a server that
  speaks the Wayland protocol on a socket.
- What it must model for the present tests: manage and render sequences and
  their order, window and seat events, focus, stacking, and pointer operations.
- Which integration tests could move to it, and the time that saves.
- How to keep it true to river: for example, run a few scenarios against both
  and compare. A wrong simulator gives green tests for broken behaviour.
- Which tests must stay on the real river.

The result is a recommendation with a cost, not the simulator. CHR-027 has the
companion task: an audit of WM tests that could be pure.
