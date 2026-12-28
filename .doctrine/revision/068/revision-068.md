# REV REV-068 — reconcile SL-039

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-039 gave each layout rule a table of default params that config can change, and took a
new root's rule out of `*rules*` into `*default-rule*`. The specs and requirements below
still state the model before it. Driven by RV-316 F-8. No requirement changes status.

## Passages

- **SPEC-002 § The layout tree.** Was: a rule sees its stored entry, read by `rule-params`
  and written by `container-with-rule-params`. Now: a value comes from the stored entry,
  the style, then the rule's defaults; writers name one param; no default is stored.
- **SPEC-002, handlers.** The step answer was `(:replace CHILDREN ENTRY)`, now
  `(:replace CHILDREN KEY VALUE ...)`.
- **SPEC-002, built-in rules.** The defaults listed are the shipped values of the table. The
  column rule's is among them, in place of `*column-rule*`. A derived rule takes its
  defaults explicitly.
- **SPEC-002, reserves.** Was: a reserve is given the stored values. Now: the params its
  rule is called with, so the style beats a default there as elsewhere.
- **SPEC-002, edits, repeatability, sources.** `tree-clear-param`; the table is one more
  thing an evaluation reads; `rule-defaults.lisp` is named and anchored.
- **SPEC-004 § Rules, the start.** The fallback is `*default-rule*`, and below a root never
  a root-only rule. New: at the release of the hold, the first context and the pinned one
  take a default set in the init file.
- **SPEC-005.** The facade table; `*rules*` is a cycle only; where the rule defaults, the
  column rule and `*default-rule*` are set.
- **REQ-035, REQ-055.** One criterion each: the new step answer; the fallback below a root.
- **REQ-062.** The description no longer says that `*rules*` gives a new root's rule.

Ten decisions carry a dated note for the same change, since a row here cannot target a
decision: DEC-024, 026, 194, 205, 206, 221, 294, 330, 410 and 507.

## Approval

The user approved this revision, the ten decision notes and the design corrections as
drafted, in one reply ("yes"), 2026-12-28.
