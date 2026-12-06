# Implementation Plan SL-011: Control socket and orrery CLI: commands and picker queries over JSON lines

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Eight phases, bottom up, following the design's dependency order (design §
Boundaries and sequencing). Each ends green and leaves something the next
uses. The commitment ledger (`commitment-ledger.toml`) maps every design
commitment and every routed RV-047 finding to the exit criteria that meet it.

```
PHASE-01 model (L1, pure) ──┬──▶ PHASE-03 table (session) ──▶ PHASE-04 convert + refuse + lookups
                            │                                        │
                            └──▶ PHASE-02 call-in-wm unwind          ▼
                                          │                    PHASE-05 queries
                                          └──────────┬───────────────┘
                                                     ▼
                                            PHASE-06 server ──▶ PHASE-07 client ──▶ PHASE-08 live (VH)
```

## Sequencing & Rationale

- **PHASE-01 before everything.** The model holds every decision the socket
  makes (parse, validate, perform, encode). Testing it as pure functions first
  keeps the socket tests few (STD-002; the user's pure-tests, thin-e2e
  preference).
- **PHASE-02 stands alone.** The `call-in-wm` fix changes behaviour for every
  caller, not only the socket (RV-047 F-2). It is small, touches only
  `session.lisp`, and can run beside PHASE-03. It must land before the server,
  which has one thread to lose.
- **The design's step 2 is split.** PHASE-03 builds the table machinery and
  its concurrency rules (RV-047 F-4) with no command converted, so the
  writer-lock and generation tests run against fixtures. PHASE-04 is then the
  mechanical conversion (about 55 definitions, not the design's "about 60") plus
  the refusing sites. Splitting keeps the large mechanical diff apart from the
  subtle one.
- **Lookups go with the conversion.** The `context` and `window` types resolve
  `@id` through `context-by-id` and `window-by-id`, so the lookups land in
  PHASE-04, not with the queries as the design's step 3 lists them.
- **PHASE-05 after PHASE-04.** The queries are thin gathers; they need
  `defquery` and the lookups.
- **PHASE-06 carries the risk.** Start, stop, rollback, the deadlines and
  ASM-003 are where RV-047 found its blocker; F-1 (probe) and F-5 (control)
  sit here. The F-2 headless arm (skip-event, second client served) also
  needs the server.
- **PHASE-07 after the server**, since the client tests need a real socket.
  F-3 and F-6 sit here.
- **PHASE-08 is by hand**: README, the river init line, the live pipeline.

Routed findings (RV-047), placed on the earliest phase their constraint
allows: F-2 → PHASE-02/EX-2 (and PHASE-06/EX-8); F-4 → PHASE-03/EX-3, with its
cold-compile arm at PHASE-03/EX-6; F-1 → PHASE-06/EX-6; F-5 → PHASE-06/EX-7;
F-3 → PHASE-07/EX-2; F-6 → PHASE-07/EX-3. The raiser verifies each against
its criterion after `slice phases`.

## Notes

Premise check at planning (2026-12-06), against the current tree. None of
these is a design defect; each is a realisation detail recorded as a
`phase = "plan"` variance in the commitment ledger:

- `window-of` lives in `src/river/river.lisp`, not `src/wm/wm.lisp`; the design
  still places `window-by-id` in `wm.lisp` (code impact), and only its
  "beside `window-of`" anchor is wrong.
- `attachable-windows`, used in the design's `windows` example, does not
  exist; PHASE-05 filters `wm-windows` by `attachable-p` (or adds that helper).
- The refusing sites are six `warn` calls plus `exit-session`'s new check:
  seven rows, as the design's table lists, against its "six" in prose.
- `*exit-session-since*` is not exported from `orrery.wm`; the F-8 test binds
  it, so it is exported or reached with `::`, per the tests' existing
  practice.
- `not-running` and `no-answer` already exist as conditions in
  `src/session/session.lisp`; `answer` maps them, and `call-unwound` joins
  them.
