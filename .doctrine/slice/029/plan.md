# Implementation Plan SL-029: A pinned context shown over the current context: one composed display plan, drawn through floats only

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The design (locked, run revision 112) turns one drawn cell into a stack of
tiers: the current context's tiles, its own floats, and the pinned context's
floats. The plan lands it bottom up: storage, then the pure display and its
drawing, then what reads the display (chrome, focus, pointer, commands), then
the saved file, then the tests that reach across all of it.

```text
PHASE-01 zoom by layer (DEC-271, today's cell)
PHASE-02 storage: roles, overlays, checks, refusals
        \
         PHASE-03 the display: tiers composed and drawn
            |            \
         PHASE-04 chrome   PHASE-05 focus
                             |        \
                          PHASE-06    PHASE-08 save and restore
                          pointer
                             |
                          PHASE-07 commands; pin and unpin
                             |
                          PHASE-09 generated runs, headless run, gates
```

## Sequencing & Rationale

- **PHASE-01 first, alone.** `DEC-271` changes today's behaviour: a maximised
  tile now leaves its context's floats drawn. It needs no pin, and it is the
  one phase that rewrites existing assertions, so it lands on its own where
  the diff is easy to read. Until PHASE-04 those floats draw without shadows,
  because `shadow-strips` still casts none under any zoom in the one plan;
  PHASE-04's per-tier zoom restores them. No user reaches that state with a
  pin, and the gap is cosmetic.
- **PHASE-02 before anything reads a second cell.** The pinned context must
  always exist and every membership reader must see it before the display can
  name it. Saving stays sequence-only here: a window pinned through the REPL
  before PHASE-08 is lost on restart, which no user path can reach since `pin`
  arrives in PHASE-07.
- **PHASE-03 is pure model plus its drawing, together.** The display is tested
  pure, but splitting it from `arrange` and `render` would leave a phase whose
  code has no caller. `wm-rendered-cells` changes here because `render` writes
  it; its full use in `drag-start-site` waits for PHASE-06.
- **PHASE-04 and PHASE-05 both need only PHASE-03.** They touch disjoint files
  (`src/model/chrome.lisp`, `src/wm/wm.lisp` chrome vs `src/wm/seat.lisp`,
  `src/wm/mode.lisp`, `src/model/switch.lisp`) and are parallel candidates.
  Run serially by default.
- **Focus before pointer.** A click on a pin must focus it in the pinned cell,
  which needs `take-focus` to resolve its own cell (PHASE-05). The strip-press
  rule for a covered window also needs PHASE-05's covered filter.
- **Pointer before commands.** `write-float-box` changes in PHASE-06 for drags,
  and PHASE-07's key resize of a pin relies on it.
- **PHASE-08 needs PHASE-05**, so that a restored pin leaves the keyboard in
  the base by the focus filter alone; it is otherwise independent of PHASE-06
  and PHASE-07 and can run beside them.
- **PHASE-09 last.** The generated runs need pin steps, which need the
  commands, and their invariants span every phase.

## Notes

- The commitment ledger (`commitment-ledger.toml`) was extracted before the
  relock and refreshed after it; retired rows carry `intent` variances citing
  `DEC-270`, `DEC-271` or `RV-123`.
- `RV-122` and `RV-123` have no routed findings: all were repaired in prose.
- `IMP-122` has landed (`DEC-269`), so no entry criterion waits on it.
- PHASE-07/VT-2 is waived until `/phase-plan` fixes the name and home of the
  pure tier choice; PHASE-07/VA-2 checks the replacement meanwhile.
- The governance edits of design sec-07 § Governance happen at reconcile, not
  in a phase.
