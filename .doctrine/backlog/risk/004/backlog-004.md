# RSK-004: With the debugger disabled, nothing chooses skip-event: an error outside the containment points ends the session

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found 2026-12-04 while authoring SPEC-001 (§ Concerns). Threatens REQ-021
and REQ-030.

`dispatch-wayland-event :around` (`src/river/river.lisp`) offers a
`skip-event` restart, but only the integration harness invokes it
(`t/headless.lisp`, `with-skipped-wm-errors`). Run with the debugger
disabled, an error outside the containment points (`run-contained`,
`evaluate-cell`) reaches `*invoke-debugger-hook*` and SBCL exits: an event
handler, manage steps 2-5 (reap, adopt, reconcile bindings, reap seats), or
an applier. *Inference* from code and SBCL's documented `--disable-debugger`
behaviour; no test shows it yet.

Options: a production debugger hook that invokes `skip-event` when no
developer is attached; or a handler in the `:around` method. Weigh with
QUE-001 (session WM, crash survival) and RSK-003 (serious conditions).

Mitigated 2026-12-15 (found stale while fixing drift after CHR-038): IMP-005 (2026-12-06, `src/session/skipping.lisp`) gave the session a debugger hook. Under `main`, an error with `skip-event` in reach is recorded and the event skipped; any other ends the WM thread, and with it `main`, so river's init starts a fresh orrery and the restart state (SPEC-004) brings the arrangement back. A WM started at the REPL still gets the debugger, by design. SPEC-001 § Failure containment now says so.
