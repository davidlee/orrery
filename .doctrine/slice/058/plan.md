# Plan SL-058: Multiple outputs

`plan.toml` has the phases and their criteria. `commitment-ledger.toml` ties each commitment of the
design to the criteria that meet it. This file says why the phases are cut and ordered as they are.

## The idea

Almost every part of orrery assumes one display. The plan first makes each part name a monitor
(orrery's lasting record of a display) while only one monitor exists, so today's tests show at each
step that nothing changed. The second display is switched on once, in PHASE-13, when every part is ready.

```mermaid
flowchart LR
  p1[1 identity,<br/>pure model] --> p3 & p12
  p2[2 prefactor] --> p3[3 one monitor] --> p4[4 stacks] --> p5[5 focus] --> p6[6 moves]
  p6 --> p7[7 pads] --> p9[9 snapshots]
  p6 --> p8[8 embeds,<br/>displacement] --> p9
  p9 --> p10[10 format 15] --> p12[12 settling,<br/>in fixtures]
  p4 --> p11[11 cutting] --> p13
  p12 --> p13[13 second<br/>display live] --> p14[14 commands,<br/>direction] --> p15[15 hold] --> p16[16 queries,<br/>feed] --> p17[17 evidence]
```

The phases run in number order. The arrows show what each really needs. PHASE-01 and PHASE-02 share
few files, and so do PHASE-11 and PHASES 05 to 08; the rest meet in `wm.lisp`, `context.lisp` or
`commands.lisp` and are serial.

## The rule that keeps each step safe

**Until PHASE-13, a running orrery has exactly one monitor. Only fixtures build two.** This follows from it:

- No build can lose a layout. The writer keeps to format 14 until PHASE-10 and signals if it meets a
  second cell. Format 15 lands whole, in one phase, so no two builds write different files with that number.
- Two interim pieces exist, each with the phase that removes it. `monitor-area` falls back to the first
  sized output while a monitor has none (PHASE-03 to PHASE-13). `show-cell` has no branch for a hold
  (PHASE-06 to PHASE-15), since no command can make one.

## Why some cuts are where they are

- **PHASE-02 is only preparation.** About 219 calls of `context-cell` are in tests. Moving them behind one
  fixture first leaves PHASE-03 with the 65 or so in `src`, which need thought. The name `context-cells`
  is taken today by "every cell of the window manager", and the design needs it.
- **PHASE-03 cannot be cut further.** The slots, the required argument, the callers and the rollback list
  stand or fall together. Its main risk is a caller that asks about a whole context and is
  given only the focused cell. The compiler does not find that, so the callers are listed by kind and reviewed.
- **Settling is two phases.** PHASE-12 proves it on fixtures and by the first property test. PHASE-13 connects
  it to river. A fault then shows which half it is in.
- **The property test starts in PHASE-12,** and later phases add their steps, so it finds faults while the
  code is fresh.
- **Cutting comes before the second display,** or a strip would draw over the neighbour.

## A useful stopping point: after PHASE-14

The slice stays whole (user, 2026-12-31): three phases are not worth the overhead of a split. The build can
be promoted here, if the user wishes, while the rest is finished.

Then both displays are laid out, survive a cable, and can be reached by key. What is missing is hold, the queries
and events about outputs, and most documents. `tree`, `plan` and the picker's preview show the focused display
only, and events do not say which display they are about. Any build from PHASE-10 on writes a state file that an
older build cannot read, so going back means a fresh start.

Before PHASE-14 there is no such point: after PHASE-13 no key reaches an empty display.

## Readings of the design

Extraction raised three points. The design's text settles each, and the criteria say so:

- Every display held, and the shared context asked for: refused. The refusal is the first of ordered steps (PHASE-05/EX-7).
- `move-to-output` from a pad: the window goes to the presented cell of the other display. Only a pin
  stays what it was (PHASE-14/EX-2).
- `:bring` with every display held: refused by its own check, since `landing-monitor` always answers (PHASE-15/EX-2).

Two statements of the design are looser than the tree, and change no decision. Section 9 says today's
tests stay "but for the arguments"; tests that name the pad slots, `wm-area` or a snapshot's fields also change. Section 10
says a failure in settling is rolled back; `settle-restore` runs in no unit today, so `settle-monitors` opens its own (PHASE-12/EX-1).

## Not in a phase

- `~/.config/orrery/commands.lisp` changes when a build is promoted. PHASE-17 writes the change down.
- Governing texts are amended at reconcile, from the list PHASE-17 makes.
