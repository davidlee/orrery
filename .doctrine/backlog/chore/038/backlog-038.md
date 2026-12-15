# CHR-038: Author the restart-state tech spec under SPEC-001, before SL-032 (pads coverage map gap 2)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the pads coverage map (gap 2; OQ-D, user 2026-12-15). A component
tech spec, child of SPEC-001: the restart-state file format, decoding,
partition and repair, restore at first manage, the saver. About 1,600 lines
unspecified: `src/model/restart-state.lisp`, `src/wm/restore.lisp`,
`src/session/restart-state.lisp`, `src/session/saver.lisp`.

Author before SL-032 starts, after CHR-037, so SL-032's reconcile amends it
by REV. Drafting sources: SL-017 design; DEC-195 to DEC-202, DEC-262,
DEC-285; SL-030 design § Save and restore. Note `restore.lisp:215-220`
writes pad fields and drops claims directly.

## Boundary (user, 2026-12-15)

Agreed with SPEC-001, following SPEC-003's § Shown cells pattern:

- SPEC-001 keeps each restart step's place in the process as a pointer:
  manage step 0, the startup order in `main`, "the saver stops last". It
  keeps `publish-state` at sequence cleanup and the subscriber contract (a
  general WM hook; the saver is its one user today), and REQ-027 (the
  handoff stays in its shared-state list).
- The new component spec (child of SPEC-001) owns the mechanism: snapshot
  contents, format, codec, validation, partition, repair; path, session
  identity, read, degradation, `.bad`; minter seeding; build, install and
  settle, the hold, quiet adoption; saver, handoff, final write.
- Anchors: `src/model/restart-state.lisp`, `src/model/handoff.lisp` (L1),
  `src/wm/restore.lisp` (L2), `src/session/restart-state.lisp`,
  `src/session/saver.lisp` (L4). SPEC-001 cites `restore.lisp` for
  `publish-state`.
- `src/session/main.lisp` (unanchored) is anchored to SPEC-001 with this work.

## Progress (2026-12-15)

Drafted as **SPEC-004** "Restart state" (component, parent SPEC-001,
descends_from PRD-001, uses SPEC-002 and SPEC-003). Requirements REQ-054 to
REQ-059 (FR-001..FR-005, NF-001), pending. SPEC-001 reduced to pointers
(step 0, publish-state, startup, shutdown) and anchors
`src/session/main.lisp`; SPEC-003's CHR-038 references now name SPEC-004.

Drafted from three pi digests (decisions, designs, code) and checked by a
pi fidelity pass (8 findings, all verified on the code and fixed), kept
under `.doctrine/state/chr038/`. Also corrected by hand: the release item
settles the restore during the drain, not before it (REQ-057); a
fallen-back rule reads its own params entry (DEC-206).

Drift found, recorded in SPEC-004 § Concerns, not fixed: DEC-203 says the
saver starts after the WM (code: before); DEC-196 says focus compares by
`eq` (code: entry by entry); `wm-pending-restore`'s docstring says only
`settle-restore` writes it. Outside scope: SPEC-001 § Failure containment
says no production handler chooses `skip-event`, but `main` sets
`*skip-wm-errors*` (`src/session/skipping.lisp`).

Awaiting the user's review of SPEC-004.

User accepted SPEC-004 (2026-12-15). Resolved.
