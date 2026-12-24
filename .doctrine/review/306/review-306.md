# Review RV-306 — reconciliation of SL-054

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit, in the default checkout, of SL-054 as merged with SL-053 (036d4dc8, then
the audit's own commits up to 8f73b600). Reviewer and author are the same agent, not the one
that implemented the slice. Lines of attack:

- Does each of the five mechanisms do what `design.md` says, at its boundaries as well as at
  the defect? Above all: is a launcher's keyboard safe from the new `clear_focus`, and can the
  wider departure rules take the keyboard from a pin?
- Do the commitments that the commitment ledger marks weak or deferred hold?
- Are the policies met on the merged tree (POL-001 zero warnings, POL-002 perturbation), not
  only in the slice's workspace?
- Which specs, requirements and decisions no longer tell the truth?

## Synthesis

**The slice does what it set out to do.** All eight defects have a test, recorded as failing
before the fix. ISS-041 was also seen on a real river before its fix. No finding is a
fault in the window manager's behaviour.

Two reading concerns were followed and are not defects. The departure rules now run for the pins
and could have dropped a seat's pointer to hidden pins when `pin` moves the window before
showing them. They do not: the pointer still names the base then. And a minimised window
previewed while its layer's neighbour hides is still committed on release (probed).

**The gate missed a warning (F-1).** A new test fixture read a variable above its definition.
A cold build reports it; the gate runs the tests first, which warms the cache, so every gate of
the slice was green. Fixed. The gap in the gate stays open as ISS-040, and until it closes "lint:
0 warnings" is weak evidence for POL-001. A cold lint still reports the older `context.lisp`
warning recorded there.

**Evidence on the merged tree.** Before the audit's fixes: gate, integration (232 tests, 2006
checks) and perturbation green, which also settles PHASE-05/EX-9, the repeat after the slices
met. After them: gate green, 33252 and 450 checks; integration and perturbation as recorded in
the conclusion.

**Standing risks.**

- The rule for a held focus request under a lock is read from river's `Seat.zig` and tested
  against orrery's model of it, not on a river.
- Nothing was tried in a live session by this audit.
- With no plan yet, the fallback among floats is the last stored, not the topmost drawn: a stated
  limit of the design.

**Accepted earlier, not reopened.** A resize on a folded *window's* strip in a float still takes
an inner edge (ISS-077). `recent-window` is unused (CHR-056). `docs/keys.md` lacks the reach
commands (CHR-057).

## Reconciliation Brief

### Per-slice (direct edit)

- **Selectors (F-4).** `doctrine slice selector add` for `docs/contexts.md`, `docs/keys.md` and
  `docs/pointer.md`, intent `design-target`. This is the change that clears `slice conformance`.
  Mirror it with a row in `design.md` section 7, Code.
- **`design.md` section 6 (F-5 a, b).** Reword the rule: a pending gesture lasts while its preview
  stays where it was; a focus command, a click, a context switch or cancel ends it uncommitted. A
  command that moves no focus acts on the preview and leaves the gesture pending. Under "A move
  to another cell", add: `unpin` from hidden pins keeps a gesture that previews the window's tile.
- **`design.md` section 5 (F-5 c).** Drop "in this way (`recent-window`, in `plan.lisp`)": the
  forward call it cites is gone.

### Governance/spec (REV)

- **SPEC-006 (F-6)**
  - Asking for focus and sending it: the values of `sent-focus` (a window, NIL, `:forgotten`,
    `:restored`); the three cases of `send-focus`; NIL is stored unsent when nothing is to be
    cleared (DEC-478).
  - Which window has the keyboard: `keyboard-window` and `requested-focus` now decide whether a
    forgotten focus sends a clear; `layer-focus` still decides nothing.
  - The seat and its focus: `focus_none` forgets `sent-focus`, it does not clear it.
  - The focus history, writers: `remember-fallbacks`, through `remember-window` (DEC-472).
  - Modes: `discard-pending` beside `leave-mode` and `end-gesture` (DEC-463).
  - The window switcher, Step: passes over a window that closed or that no shown cell holds
    (DEC-479).
  - Pointer drags: the site may be a folded strip in a float (`press-site`), a swap there takes the
    float, a resize moves the float's outline edge or nothing when it is minimised (DEC-470);
    "zoomed" means by an open window.
  - Open questions: remove the one on IMP-090. Decisions: add DEC-463, DEC-470, DEC-472, DEC-478,
    DEC-479.
- **REQ-066 (F-6)**: a forgotten focus is sent again when a window is wanted; with none wanted,
  `clear_focus` goes only when a window has the keyboard or river holds a request for one. Add that
  case to the criteria.
- **SPEC-003 (F-7)**
  - Departures: before "focus is cleared", the window the base's layout shows, recorded last
    (DEC-472); cleared only when the context shows no open window. State the topmost float as drawn.
  - The departure rules, and Definitions and commands: `with-pad-departures` is
    `with-overlay-departures`; a move with the pins or a pad at either end is wrapped (DEC-363).
  - Concerns, "The departure rule spans four files": `departed-cell-p` is in
    `src/wm/departures.lisp`.
- **REQ-050 (F-7)**: the same two changes, in the statement and the first criterion; the preview
  criterion covers a move into or out of the pins.

### Decisions (dated note in the record's body)

A revision row cannot target a decision; earlier reconciles appended dated notes.

- **DEC-008, DEC-263 (F-8)**: a seat that remembers nothing in the context takes the window it
  shows (DEC-472).
- **DEC-250 (F-8)**: `strip-focus-window` is retired; a direction and a press share
  `subject-window`, by the pressing seat's history (DEC-474).
- **DEC-284 (F-8)**: the two rules also run on a move into or out of the pins (DEC-363).

## Reconciliation Outcome

Reconciled 2026-12-24. The user agreed to the drafts ("y").

### Direct edits applied

- Selectors (F-4): `docs/contexts.md`, `docs/keys.md` and `docs/pointer.md` added as
  design-target, mirrored in `design.md` section 7.
- `design.md` section 6 (F-5 a, b): what ends a pending gesture; `unpin` from hidden pins.
- `design.md` section 5 (F-5 c): the `recent-window` example removed.

### REVs completed

- REV-059 (`reconcile-sl-054`): done. SPEC-006 and REQ-066 (F-6); SPEC-003 and REQ-050
  (F-7). Rationale in `revision-059.md`. The SPEC-003 file list also gained
  `tier-visibility.lisp`, which the brief did not name.

### Records (not by REV)

- DEC-008, DEC-250, DEC-263, DEC-284 (F-8): dated notes appended.

### No writes needed

- F-1, F-2, F-3 and F-9 were fixed during the audit.

Reconcile pass complete. Handoff to /close.
