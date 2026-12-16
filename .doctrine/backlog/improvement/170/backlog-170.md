# IMP-170: Motion policy in style: duration and easing per transition kind

SL-037 (DEC-330) keeps camera scroll duration (180 ms) and easing (cubic-out)
as params on the `run-h` root for now. A style-level motion policy is wanted
later: style supplies defaults and overrides for duration and easing, likely
keyed by transition kind once the frame-plan stage has more than camera scroll.

Open questions:

- Style slot shape: one camera duration/easing pair, or a motion policy keyed
  by transition kind.
- How root params override style defaults.
- Validation for durations and easing names.
- When to add the shipped-style perturbation row (POL-002).
