`river_seat_v1.window_interaction` fires for a press that river handles
itself — a press no `river_pointer_binding_v1` claims. When orrery binds the
button (`Super+MouseLeft` → `drag-under-pointer`, `Super+MouseRight` →
`drag-resize`), river runs the binding and sends no interaction, so **nothing
focuses the window under the pointer**. `click-focus` (`src/wm/seat.lisp`) is
what the interaction posts, so a bound press that should behave like a click
calls it.

Consequences, all seen at once in IMP-109:

- **There is no free raise.** `show-floating` orders floats by focus recency,
  so the focused float is the front float; taking focus *is* raising it.
  Without the click-focus, a drag of an unfocused float slid it around behind
  the focused one.
- **A focus change invalidates the rendered plan.** `plan-current-p` compares
  the focus history (`plan-history`), and the plan's float order and chrome
  selection come from it. A drag that focuses at its grab makes the plan it
  hit-tested stale in the same manage sequence; `settle-drags` then ends the
  drag it just started. So `start-drag` holds `(fresh-plan wm cell)` — the plan
  of the state the grab leaves, which `arrange` stores later in the same
  sequence — rather than the rendered plan.
- Only `presses` are handled on the binding interface (DEC-010).

- Only `presses` are handled on the binding interface (DEC-010).
- **A binding that refuses still swallows the press.** River would have focused
  the window (and offered the click); a claimed press that starts nothing is
  dead instead. So focus at the *press*, before deciding whether the gesture
  has anything to do — `Super+MouseRight` over a float refuses a resize and
  must still focus it (IMP-109, third pass).