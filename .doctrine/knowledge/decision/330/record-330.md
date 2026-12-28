inq-3 for SL-037: default duration and easing for camera scroll, and where they are configured.

- Defaults: duration **180 ms**, easing **cubic-out**. Duration `0` disables motion.
- Configuration: both live as params on the `run-h` root: `:duration` in milliseconds (default 180) and `:easing`, a symbol naming a closed-form easing (default `cubic-out`). They are read through the same root-param path as `:width` and `:margin` (DEC-221). No style slot, no shipped special, no perturbation row; tests pass both explicitly (STD-001). At the REPL they change with `tree-set-param`, and one strip can override them.
- Numeric rationale: 180 ms is about 11 frames at 60 Hz — clearly eased yet immediate on a wide scroll. 120 ms reads as a jump on wide strips; 250 ms or more feels sluggish when stepping across columns. `cubic-out` leaves quickly and settles gently, which suits focus-follow; `linear` is mechanical, `smoothstep` starts too slowly, and `expo-out` is almost over before it begins.
- The user wants a style-level motion policy later. That is deferred: this decision keeps the knobs on the strip for now, and a style policy can later supply defaults or overrides without changing the pure motion layer.

Rejected: shipped specials (global `setf` is convenient but costs perturbation rows and test bindings and splits scrolling knobs from the root's `:width`/`:margin`); root params plus shipped-special defaults (two homes and extra configuration semantics for this slice); hardcoding the values (no way to tune or disable without a rebuild).

Consequences:
- Camera scroll animates by default; existing tests that assert a settled camera immediately must pass `:duration 0` or wait for settle.
- Tests that exercise motion pass duration and easing explicitly (STD-001).
- The default perturbation run gains no row, as with the other `run-h` root params.
- A style-level motion policy (duration/easing per transition kind) is a follow-up.


Amended 2026-12-16 (user, on inq-11 of SL-037, "A"): :easing is a keyword, :cubic-out or :linear, so that it survives a restart; a bad :duration or :easing means no animation and one warning. The defaults stand. See DEC-342.



## Amended 2026-12-28 (SL-039 reconcile, RV-316 F-8; user reply "yes")

`:duration` and `:easing` are still params of the root, 180 ms and `:cubic-out` as shipped. Their defaults are in `*rule-defaults*`, which config changes with `(setf rule-default)`, and they have a perturbation row (DEC-502). That replaces "no shipped special, no perturbation row".
