The user chose the active-tier shape on 2026-12-11, with one rule made explicit.

**Resolve the window, then point the seat.** A focus action carries the *window* it means through resolution: the composed display answers which occurrence is drawn (the topmost tier that holds it), the window is raised in that cell's history, and the seat points at that cell. `SEND-FOCUS` and the focus ring then read the drawn occurrence from the composed display. Without the window carried through, pointing the seat at the pin would focus whatever the pin last focused rather than the window the action named — the case where one window is drawn in both tiers.

Two sites need the rule stated rather than assumed, because both were written when one cell was presented:

`ENTER-CONTEXT` settles each seat on the incoming cell by raising that cell's remembered window. Across a switch the pin is still drawn, so the focused window must be captured before the switch and kept when its pinned occurrence stays shown; focusing a base-only window then hands the keyboard back to the base without erasing what the pin remembers.

The command readers reach the base: `FOCUSED-WINDOW` is `(SEAT-FOCUS (CURRENT-SEAT) (PRESENTED-CELL))` and `CLOSE-WINDOW` acts on the presented cell's selection. A pin can hold the keyboard while a binding acts on another window unless those readers take the seat's resolved focus. The cell-local history and selection helpers stay as they are; only their callers change.

Restore is untouched here: the saved focus format stays per context, and restore lands on the restored base cell. Resuming keyboard focus on a pin after a restart would need a restore rule of its own, which `inq-restore-shape` records as the default.


Note 2026-12-11 (SL-029 design inquiry; the user tightened this before drafting, as an amendment rather than a new question).

Resolution is by membership first. The drawn occurrence wins a tie between one window held in two tiers, but drawn-ness cannot decide whether a press has a target at all: a folded strip names a child whose content is hidden, so requiring a drawn occurrence before the history write would make that press unable to open the child it names.

The strip's own cell names the candidate, and the press raises the window in that cell's history before resolution; the raise is what reveals the child. Keyboard focus and the focus ring then resolve against the composition the same manage pass produces, which the manage order allows: `PRESS-STRIPS` runs before `ARRANGE`.


Amended 2026-12-12 (SL-029 drafting; the user agreed to this departure). It replaces the note above where a strip press names a window that is also pinned.

The design leaves a covered window, one a higher tier holds, out of the history that chooses what a group or fold opens on. Raising it in the strip cell's history would therefore not open the fold on it, and opening there would show an empty space. So the press focuses the first window under the strip that is not covered, which opens the fold on that window. If all are covered, it focuses the pin. A press naming a window that is not covered is unchanged.



Note 2026-12-15 (SL-032 reconcile; user approved): a restore can now put the keyboard in a shown pad. It does so when the keyboard was there and one of the windows the pad owns came back with a saved focus entry (DEC-296). For a pin, a restore still lands on the base cell.
