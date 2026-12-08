`plan-placement`, and therefore everything built on it, type-checks its plan: `(plan-placement nil nil)` signs `TYPE-ERROR: The value NIL is not of type ORRERY.MODEL:PLAN` (struct accessor on NIL). There is no tolerant reading of a missing plan.

So an optional site must be decided *before* any plan is read. The pre-IMP-109 drag code did it with `(and window (resize-edges plan window position))`; when the kinds were split for `:move`, that guard became `(and (eq :resize kind) (not float-p) (resize-edges ...))` — true when there is no window either, so a press over a gap read a NIL plan.

The shape that survives: one function answers the whole question from the site — `site-drag` returns `(values kind edges)` or NIL and starts `(when window ...)` — and the caller branches on that answer. "Is there something here?" precedes "what does it want?".

Measured on SBCL 2.6.9: `(orrery.model::resize-edges nil nil nil)` → TYPE-ERROR; the fixed `(site-drag nil nil '(-5 . -5) :resize)` → NIL. See RV-094 F-3/F-4.