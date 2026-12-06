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

## Synthesis

**Overall:** acceptable. No blocker or major was raised or found; all five
findings were maintenance-class and are fixed.

**Synopsis.** The SL-015 code was behaviourally sound: merge algebra, byte
counting, refuse-before-store and parser totality all held. The findings were
about holding each idea once. All four were disposed `fix-now` in one
behaviour-neutral commit, `23be7ba5`, after the slice closed. This is a small
post-close code commit, not a reopened phase:

- F-1: the five bounds are `defconstant`s in `src/model/attributes.lisp`. One
  predicate, `within-attribute-bounds-p (key-count object)`, serves the payload
  (from `parse-attributes`) and the record (from `within-record-bounds-p`). The
  refusal message formats its figures from the constants.
- F-2: `merge-attributes` takes `map`, and its docstring now names it.
- F-3: `t/fixtures/attributes.lisp` holds one payload builder and one
  octets/characters pair. The fix went further than the finding: the commands
  tests also had a second, format-based payload builder, and it is gone too.
- F-4: the command-doc test builds its figure anchors from the constants, so
  doc/bound drift now fails it.
- F-5 (second pass, raised after the first conclusion): the grammar, bounds,
  parser and encoder moved from `control.lisp` into `attributes.lisp`, which
  now loads after it, in `3b2030e3`. The attributes concept is one file;
  `control.lisp` keeps only the encoder dispatch's call.

**Standing risk.** The `set-window-attributes` docstring is still a literal.
F-4's test catches drift, but it does not prevent it. Building the docstring
from the constants at read time (`#.`) was rejected because it is too clever for
the gain. The size tests' own literals (8192, 8193, …) are intentional: they own
their arithmetic, independent of the predicate and its constants.

**Evidence.** Unit suite 5859/5859, `just lint` 0 warnings. The integration and
perturbation runs were not re-run: no integration test and no shipped default
changed.

**Haiku.**

> Five numbers, five homes —
> now one shelf holds every bound;
> the test checks the doc.
