# Notes SL-032: Persist the shown pad: the pad slot and its flag survive a restart

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Review passes (2026-12-15, inquiry sufficiency)

Codex checked the map and draft against the current focus and restart code.
Quotient Pi `review` spent $0.0317 across two runs. The first hit its context
ceiling after reading whole files. The continuation confirmed that closing a
base window can leave a shown-pad occurrence at the history head while the
live keyboard stays in the base. DEC-296 needs an explicit choice between
the history heuristic and persisting the primary seat's pre-restart focus tier.

Pi missed that the draft already sets the active-cell pointer and changes the
headless assertion to `keyboard-focus`. That assertion checks the WM's choice.
The recording-window fixture can check key delivery through river in the same
restart test.

## Design review (2026-12-15)

RV-173, concluded. Both review points above were accepted: DEC-290 and DEC-296
now save whether the pad had the keyboard, and the headless test types a key.

Codex then raised F-5 to F-8 on revision 39. F-5, F-6 and F-8 are repaired.
F-7 is answered as no defect: the decoder already refuses a float with no box.

Codex verified F-5 to F-7 and contested F-8 once: the REQ-054 entry lacked the
workspace fallback. That is repaired and answered, not re-verified; the user
locked the design on that basis (run revision 45).

**Further pass:** none before planning. Whether river delivers the key to the
restored pad, and whether the headless comparison stays exact, is settled by
running the test.

## PHASE-01 (2026-12-15)

**Departures from the design's letter, for the audit**

- `t/pads.lisp` and `t/fixtures/wm.lisp` changed, which § Code impact does not list. The
  test helper `stored-active-cell` read the slot the new `seat-stored-cell` reads, so it
  was retired. Agreed with the user before the phase started; selectors added.
- A third hand-written body, the "no focus" row of `the-body-must-hold-each-key-once`,
  also needed `:pad nil`. The design names two.
- `decode-body-form` checks the focus and the pad before the windows and contexts, to
  save a level of nesting. A file with several faults may name a different one first.

- `plan.toml` VT-2 and VT-3 keywords were corrected after the phase. They were guessed
  before the tests existed, and the tests use `pad-literal` and `keyboard-place` instead of
  the guessed text. They now name the tests themselves. No criterion changed.

**Negative controls (VA-1)**, each reverted:

| scratch edit | failed |
|---|---|
| no `resume-pad-focus` call, arrangement comparison disabled | `the-arrangement-survives-a-restart`: "b" never reached the pad's file |
| `(setf seat-focus)` in place of the pointer write | `a-restart-keeps-the-keyboard-and-the-focus-order-apart`: `:pad`, the focus order changed |
| `snapshot-equal` without the pad | `hiding-a-pad-publishes-though-nothing-else-changed` |

**Open in the design, now settled:** river delivers the key to the restored pad, and the
headless comparison stays exact with the pad in it.

**Final gates** (at `38b74ddb`, fresh `nix develop`): `just gate` 15799 checks, 0
failures, lint 0 warnings; `just integration` 1144 checks, 0 failures; `just perturb`
all pass. Integration took 88.7 s against its 75 s budget; it took 87.9 s before this
slice (CHR-028, already open). No code review of the phase was run.

## Audit (2026-12-15)

RV-174: no defect in behaviour. Promoted to `main` and `stable` at `8dabf908` before the
audit; the user restarted onto it with a converted file and all 21 contexts came back
(CHR-041). One test-message fix followed, `ef02efa4`. What reconcile owes is
in RV-174 § Reconciliation Brief.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-15 · audit concluded, before reconcile · ef02efa4

### Produced

DEC-290, DEC-291, DEC-295, DEC-296; RV-173, RV-174; CHR-041 (resolved); code `b4da4229`,
`e3ec812a`, `38b74ddb`, `ef02efa4`

### Learned

DEC-296 (the history head is not where the keyboard is); RV-173 F-6 (river keeps
its focus while no orrery runs)

### Open

RV-174 § Reconciliation Brief (for `/reconcile`)
