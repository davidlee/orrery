# Review RV-070 — code-review of SL-015

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Post-close code review of everything SL-015 added between `12ba9adf` (preflight)
and `@`: `src/model/attributes.lisp` (new), `src/model/control.lisp`,
`src/wm/wm.lisp`, `src/commands/{commands,queries}.lisp`, `src/packages.lisp`,
`orrery.asd`; tests `t/{attributes,control,commands,control-headless}.lisp` and
`t/fixtures/attributes.lisp`. The audit (RV-069) covered conformance and evidence;
this pass asks only what a staff engineer would ask of the code itself.

Four threads, four questions:

1. **Correctness.** Does `merge-attributes` implement the stated algebra (set,
   overwrite, delete, canonical sort, identity on an empty payload, no input
   mutation, string keys)? Are the bounds counted in the unit they claim (UTF-8
   bytes, not characters; parses normalised, not raw text)? Does the funnel
   refuse *before* storing, and leave the old record whole? Does the parser total
   every malformed shape into `bad-arguments` without signalling? Do the encoders
   reproduce the record (verbatim keys, arrays as arrays, `{}` for none)?
2. **Refactoring / DRY.** Is each limit held once, or restated until the refusal
   message and the caller docstring can drift from the predicate? Are the two
   bound predicates one idea or two? Does a helper exist twice under two names?
3. **Cohesion & coupling.** Does the model/wm/commands split follow ADR-003 (pure
   decisions below, thin appliers above)? Is the parser with the parsers and the
   encoder with the encoders, or is the attributes concept smeared across files?
   Does the command stay a one-line applier, and does the window own the record
   rather than the cell or the layout?
4. **Test quality.** Do the tests assert behaviour with a named mutant behind each
   `rejects:` comment, or shape? Is the fixture table isolated (STD-003) and the
   shipped table untouched? Do the size tests own their arithmetic independently
   of the predicate? Which significant risk is unproven?

Cadence: ad-hoc (post-close). Findings land here on RV-070 with facet
`code-review`. Dispositions are **deferred to the audit** by operator
instruction (2026-08-02): the pass raises and hands over; the auditor answers.
Nothing below is a blocker; SL-015 is already `done`, so this pass cannot gate
it.
