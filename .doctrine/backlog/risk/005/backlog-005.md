# RSK-005: A seat stuck in a key-eating mode leaves the keyboard unusable

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** mitigations present: cancel keys in `src/wm/mode.lisp:8,23` [read]; early watch `src/wm/bindings.lisp:164` [read]; two-phase stop `src/wm/wm.lisp:389-395` [read]; SL-006 close commit 2acb1b3c172e [inferred]. Residual (watch starting with modifier held) still open: `src/wm/mode.lisp:87-95` [read]. Default cancel keys now include `space` [read].
- **Left:** Detect a watch/on-release mode that starts while its modifier is already down (startup, live edit); cancel keys remain the only exit.
- **Out of date in the text below:** mostly accurate; "default Escape, Ctrl+g" omits `space`.

Raised in SL-006 design (inq-governance, 2026-12-04).

While a seat's active keymap eats unbound keys (DEC-056), river discards
every key the keymap does not bind. If the seat cannot leave the mode, the
keyboard reaches neither orrery's root bindings nor any window. Only the
REPL or removing the seat recovers it.

Paths into it, and their mitigations:

- **A keymap with no way out.** Cancel keys (default Escape, Ctrl+g) are
  injected into every non-root keymap (DEC-054). Only passthrough opts out,
  and it neither eats nor lacks an exit (DEC-057).
- **Fast tap in an on-release mode.** river sends no modifier snapshot, so a
  release before the watch starts is never reported (SL-006 research X2).
  The watch mask covers keymaps one key away, through keymap targets and
  commands that declare the keymap they enter, so the modifier is watched
  before the mode is entered (DEC-055, DEC-061).
- **Stale armed flag.** The eat flag lives on river's seat and survives the
  bindings-seat object and the window manager. Reconcile cancels it on
  leaving an eating keymap (DEC-056). Stop is two-phase: every seat leaves
  its mode and the cancel lands in one manage sequence, and `stop` goes out
  in the next (DEC-062; a cancel in the stop sequence is lost).

Residual: a watch that starts while its modifier is held is not detected
(startup, or a live edit adding an on-release keymap); the cancel keys still
exit.

Verification: SL-006's manual nested-river check covers stuck-mode recovery
(DEC-059).

## SL-006 outcome (2026-12-05)

All three mitigations shipped (cancel injection, the early watch, the
two-phase stop) with headless tests, each shown to fail against a mutant.
VH-1 passed by hand under `just nested`: switcher feel, fast tap, and
stuck-mode recovery with Ctrl+g and Super+Ctrl+g (SL-006 notes § VH-1
result). Super+Escape was not pressed by hand, because the host WM takes it
(RV-028 F-8, tolerated).

Stays open for the residual above: a watch that starts while its modifier is
held is not detected; the cancel keys still exit.
