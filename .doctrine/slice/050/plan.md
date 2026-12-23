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
- **PHASE-01 wires the real reply path (RV-291 F-1, RV-290 F-4).** The rows
  kind's fetch hands the raw host result to `Rows.reply` from PHASE-01 on. The
  legacy kinds keep their decode-then-load path. So the timing covers the
  production callback, and the just-under and just-over 1 MiB real-source check
  stays in the feasibility phase, as design sec-6 places it. PHASE-04 rewires
  fetch with tickets and repeats both checks (PHASE-04/EX-7, EX-8): the
  comparison with the rows shown exists only once `Flow` does, so PHASE-01's
  timing result is provisional (RV-291 F-2).
- **PHASE-02 does not depend on PHASE-01's logic.** It needs only the `rows`
  entry in `DEFAULTS`. Request merging can run in parallel with the scale
  check, but the plan runs it serially. The phases are small, and a failed
  scale check could change request fields such as a source row cap.
- **`Flow` comes before the panel.** Every race in sec-2 is a literal-event
  test in PHASE-03, so PHASE-04 only wires events and carries out effects.
  PHASE-04/VA-3 checks that no flow decision is left in `pick.luau`. Ranking
  and selection moves stay in the panel (design sec-3), so selection retention
  on a refresh, and the query-to-item path, are witnessed in the panel
  (RV-290 F-1, RV-291 F-3).
- **The wiring witness has two parts (RV-288 F-11).** In PHASE-04 the agent
  runs the races in a private headless noctalia session. The negative control
  is a scratch build whose `onClose` does not feed `close` to `Flow`, which must
  run the late action. Escape is not captured, so a mutated `onKey` could not
  show the fault (RV-291 F-4). The user's
  VH pass of the same list is deferred to PHASE-05, so the user checks the
  panel in one sitting.
- **PHASE-05 waits for a promote.** The config must match the promoted build,
  and only the user runs `just promote`. EN-2 is the user's act. The config
  migration is unshipped and has no tests (PRD-003). Close-out runs `just gate`
  and `just perturb` (POL-002).

## Notes

- The flag chords are `ctrl+h` and `ctrl+o`. The first choice, `ctrl+a`, took
  select-all from the query input in every kind (RV-291 F-7). The user moved it
  to `ctrl+o`, and DEC-437 was amended. noctalia's input binds neither chord.
  The design run was reopened for the change (RV-292).
- Test names in `VT` keywords are the names the workers must use. Keywords are
  substrings, so a test named `source-rows-trailing-null-is-dropped` satisfies
  `source-rows-`.
- The routed findings RV-288 F-9 and F-11 close after `slice phases`, against
  PHASE-01/VT-2, PHASE-01/VA-1, PHASE-03/VT-3 and PHASE-04/VA-2 (F-9), and PHASE-04/VA-1 and
  PHASE-05/VH-2 (F-11).
- PHASE-01's scale check was over budget (EX-5). The user chose DEC-454's
  remedies: lean row code, top-80 ranking in every kind, and a rows reply in
  two callbacks. They added PHASE-01/EX-7 and VT-3 and PHASE-04/EX-9 (appended;
  no id renumbered). Narrowing from the previous result was not adopted.
- The commitment ledger is `commitment-ledger.toml`, beside this file.
