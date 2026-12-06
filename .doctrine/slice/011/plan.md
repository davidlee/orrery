# Implementation Plan SL-011: Control socket and orrery CLI: commands and picker queries over JSON lines

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Nine phases, bottom up, following the design's dependency order (design §
Boundaries and sequencing). Each ends green and leaves something the next
uses. The commitment ledger (`commitment-ledger.toml`) maps every design
commitment and every routed RV-047 finding to the exit criteria that meet it.
Array order in `plan.toml` is execution order; PHASE-09 was added at plan
review and runs before PHASE-06.

```
PHASE-01 model + dev shell ──▶ PHASE-03 table ──▶ PHASE-04 lookups, convert, refuse ──▶ PHASE-05 queries
PHASE-02 call-in-wm unwind (independent; serial: shares packages.lisp)                        │
        └───────────────────────────────────────────┬───────────────────────────────────────┘
                                                     ▼
                         PHASE-09 answer ──▶ PHASE-06 socket server ──▶ PHASE-07 client ──▶ PHASE-08 live (VH)
```

## Sequencing & Rationale

- **PHASE-01 before everything.** The model holds every decision the socket
  makes (parse, validate, perform, encode), tested as pure functions (STD-002;
  the user's pure-tests, thin-e2e preference). It also settles the dev shell
  (jzon, socat, jq) once, so no later worker needs a new environment.
- **PHASE-02 stands alone.** The `call-in-wm` fix changes behaviour for every
  caller (RV-047 F-2). It needs a running WM, so its test is an integration
  test beside the existing `call-in-wm` tests, not the pure test the design
  sketches. It shares `packages.lisp` with PHASE-03, so it runs serially.
- **The design's step 2 is split.** PHASE-03 builds the table machinery and
  its writer rules (RV-047 F-4 arm b) with no command converted. PHASE-04 is
  the mechanical conversion (about 55 definitions) plus the refusing sites and
  the id lookups the new types resolve through. Types register at compile
  time, so a command can use a type defined earlier in the same file.
- **PHASE-05 after PHASE-04.** The queries are thin gathers over the lookups.
- **PHASE-09 splits `answer` from the server.** Request-to-reply mapping,
  the error names, and the table provider (RV-047 F-4 arm a, the captured
  table) are testable against a headless WM without a socket. This keeps
  PHASE-06 to the socket's lifecycle and serving loop.
- **PHASE-06 carries the risk.** Start, stop (amended: unlink right after
  admission ends, listener still open), rollback, the deadlines and ASM-003;
  RV-047 F-1 (probe) and F-5 (control); F-2's socket arm.
- **PHASE-07 after the server**, since the client tests need a real socket.
  F-3 and F-6 sit here. `just integration` builds `orrery-cli` and passes its
  path to the test.
- **PHASE-08 is by hand**: README, the river init line, the live pipelines.

Routed findings (RV-047), placed on the earliest phase their constraint
allows: F-2 → PHASE-02/EX-2 (and PHASE-06/EX-8); F-4 → PHASE-03/EX-3 (arm b,
cold-compile arm at EX-6) and PHASE-09/EX-2 (arm a); F-1 → PHASE-06/EX-6;
F-5 → PHASE-06/EX-7; F-3 → PHASE-07/EX-2; F-6 → PHASE-07/EX-3. The raiser
verifies each against its criterion after `slice phases`.

Not taken (RV-049 F-10): drafting `bin/orrery` alongside the server. Its tests
need the server, and the script is small.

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
- The design sketches the `call-in-wm` unwind test as pure; it needs a
  running WM, so it is an integration test (RV-049 F-2).
- `*exit-session-since*` is not exported from `orrery.wm`; the F-8 test binds
  it, so it is exported or reached with `::`, per the tests' existing
  practice.
- `not-running` and `no-answer` already exist as conditions in
  `src/session/session.lisp`; `answer` maps them, and `call-unwound` joins
  them.
