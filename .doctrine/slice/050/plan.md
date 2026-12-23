# Implementation Plan SL-050: Picker rows kind: any command's rows, flag keys, an action list per row, and refresh

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Five phases build the rows kind from the leaves up, the same way DEC-388 splits
the picker. Decisions go into pure `lib/*.luau` modules, which are tested under
`luau`. `pick.luau` stays the thin panel, which is checked in a real panel.

```
PHASE-01 row contract + scale check ──┐
PHASE-02 request fields + chords ─────┼─▶ PHASE-03 flow ─▶ PHASE-04 panel ─▶ [user promotes] ─▶ PHASE-05 docs, config, close-out
```

## Sequencing & Rationale

- **The scale check comes first (design sec-4).** Design sec-4 says the 25 ms
  callback budget is measured before the rest is built. A failure would reopen
  the design with the user. The check is only honest if it times the real reply
  path: decode, the row contract, ranking and rendering. So PHASE-01 builds
  `Rows` for real, adds a bare `rows` kind that lists a source, and uses
  throwaway timing. Enter, actions and flags come later.
- **`Rows.reply` lands in PHASE-01.** A host result becomes items or a problem
  in one pure function, which checks `stdoutTruncated` and `timedOut` before it
  decodes. This is where RV-288 F-9's control lives: a negative control against
  an adapter that only checks decode success. `Flow` stays a leaf module that
  requires nothing. `flow_test` runs host results through `Rows.reply` into
  `Flow.step`, so sec-6's flow row still holds (PHASE-03/VT-3).
- **The real-source 1 MiB check moves to PHASE-04.** Design sec-6 puts the
  just-under and just-over 1 MiB row in the phase-1 feasibility check. F-9's
  placement constraint says it needs a rows kind that renders, with the
  adapter that reads the host flags. PHASE-04 is the first phase with both.
  This is a realisation variance (basis: RV-288 F-9), recorded in the
  commitment ledger.
- **PHASE-02 does not depend on PHASE-01's logic.** It needs only the `rows`
  entry in `DEFAULTS`. Request merging can run in parallel with the scale
  check, but the plan runs it serially. The phases are small, and a failed
  scale check could change request fields such as a source row cap.
- **`Flow` comes before the panel.** Every race in sec-2 is a literal-event
  test in PHASE-03, so PHASE-04 only wires events and carries out effects.
  PHASE-04/VA-3 checks that no rows-kind decision is left in `pick.luau`.
- **The wiring witness has two parts (RV-288 F-11).** In PHASE-04 the agent
  runs the races in a private headless noctalia session, which a scratch build
  with an unrouted `onKey` must fail. That is the negative control. The user's
  VH pass of the same list is deferred to PHASE-05, so the user checks the
  panel in one sitting.
- **PHASE-05 waits for a promote.** The config must match the promoted build,
  and only the user runs `just promote`. EN-2 is the user's act. The config
  migration is unshipped and has no tests (PRD-003). Close-out runs `just gate`
  and `just perturb` (POL-002).

## Notes

- Test names in `VT` keywords are the names the workers must use. Keywords are
  substrings, so a test named `source-rows-trailing-null-is-dropped` satisfies
  `source-rows-`.
- The routed findings RV-288 F-9 and F-11 close after `slice phases`, against
  PHASE-01/VT-2, PHASE-03/VT-3 and PHASE-04/VA-2 (F-9), and PHASE-04/VA-1 and
  PHASE-05/VH-2 (F-11).
- The commitment ledger is `commitment-ledger.toml`, beside this file.
