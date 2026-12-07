`cell-%plan` (and the plan `evaluate` returns) is a pure function of tree, rules, style and marks — no clock, no tick counter. Two callers rely on that:

- `plan-current-p` decides whether to replan, by comparing the stored plan against a fresh evaluation.
- `drag`'s `same-tiles-p` dedupes retiling during a pointer drag the same way.

If time entered `evaluate` — interpolating positions there, for instance — every manage would produce a "new" plan, and both comparisons would break, plus the drag would fight the tween.

Layout semantics *may* enter the plan (SL-020's cell-owned camera displacement, because windows off the strip must be clipped and hit-tested there). Presentation may not. Motion therefore sits strictly after `evaluate`: `evaluate → (shown plan) → motions → frame plan → render`. The plan is still a value; render, chrome and raise operations take whichever plan they need and do not change.

Naming: "shown plan" is already taken — the plan after marks and zoom, which DEC-137 says render uses. Call the animated one `frame plan` or `presented plan`. See IMP-103.
