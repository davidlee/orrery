<!--
Provenance: interpretation artefact for RFC-004. The author's adjudication of
rfc-004-critique-web-reviewer.md, made on 2026-12-09 against
rfc-004-research-orrery.md. This is argument, not observation: every verdict
names the evidence it rests on or says that judgement alone carries it. No
verdict here is a decision; accepted points become inflection points in
rfc-004-tensions.md.
-->

# Disposition of the review

Nine challenges, three corrections they forced (two to the reviewer, one to
RFC-004's own first draft), and one coupling that changes the shape of the
question. Verdicts: **accept** (the point changes the RFC), **partial** (the
shape is taken, the premise or the prescription is not), **reject** (none).

| # | Challenge | Verdict | Effect |
|---|---|---|---|
| 1 | A wrapper is not a structural container | accept | "a wrapper is a container with one child" is struck; T1 |
| 2 | Definition / instance / expression / registry / evaluation | accept | replaces symbol-versus-value; T2 |
| 3 | Traits are contract transformations | accept | T3; and it absorbs the transform axis |
| 4 | Selection must reconcile with occurrence identity | accept, and strengthened | T4 |
| 5 | Failure containment is a policy decision | accept | T5 |
| 6 | Provenance, not introspection | accept | T6 |
| 7 | Coverage obligations, per semantic distinction | partial | T7 |
| 8 | The extension surface as a product census | accept | T8 |
| 9 | Moving from seam to solution too quickly | partial | RFC restructured: questions, not answers |

## Corrections the reviewer's own evidence forces

**Against the reviewer, 1: the testing "middle band" is not unexplored.**
`t/fixtures/wm.lisp` is headed "Hand-built WMs, seats and outputs; no
compositor" and supplies a versioned river-global stand-in (`river-manager`,
`:20-23`), sized outputs and windows (`:8`, `:24`), and adoption and
registration helpers (`:30`, `:41`). Five suites then drive the real `wm/` code
with no compositor at all: `t/chrome-headless.lisp`, `t/control-headless.lisp`,
`t/context-headless.lisp`, `t/drag-headless.lisp`, `t/layer-shell.lisp`. The
claim that a simulated-compositor harness would be new work is wrong; the
harness exists and transcripts are what is missing. See T7.

**Against the reviewer, 2: the selection is already occurrence-keyed, and my
proposal would have lost that.** The stored selection is
`(window, levels, tree, history)` and it applies only when window, tree and
history are `eq` to the current ones (`src/model/selection.lisp:16-38`). The
tree is part of the selection's identity, which is precisely the occurrence
disambiguation the reviewer asked for. Separately, a container can be selected
by identity through the outline (`selection.lisp:151-161`), though only when it
lies on some window's lineage. So the reviewer's point is right (a bare path of
container ids is ambiguous across occurrences, and RFC-003 `:72`, `:77`, `:84`
govern the vocabulary) while RFC-004's proposed remedy was worse than what the
code already does. T4 states the corrected question.

**Against RFC-004's own first draft: the respondent's tail is not discarded.**
The first draft claimed `direction.lisp:241` throws away the tail returned by
`climb-answer`. It does not: `:240-243` binds `(answer tail)` and destructures
the tail. All three climbing call sites capture it — `resize.lisp:134`,
`direction.lisp:240`, `drag.lisp:121`. The real gap is narrower and still
worth T6: the protocol *names* its respondent everywhere and *records* it
nowhere.

## What each accepted verdict changes

**1 (wrapper).** The challenge is accepted on stronger evidence than it
offered. The tree has one meaning for a lineage node: it groups windows. Three
mechanisms read lineage as an address space — `selected-lineage` resolves a
selection by `nthcdr` over it (`selection.lisp:40-53`); `:step` asks the
window's immediate parent; `already-grouped-p` asks whether a parent is the
root (`tree.lisp:544-556`). A node with no grouping meaning would silently
re-point a level-based selection and change what `:step` and grouping mean.
`normalise` is *not* the obstacle — `transparent-p` parameterises compaction
(`rule.lisp:24-32`, `tree.lisp:830-834`) — which sharpens the reading: the
design already treats a one-child container as a compaction artifact, not a
policy site. Hence the reviewer's three topologies stand, and "a wrapper is a
container with one child" was wrong as written.

**2 (identity).** The five-way split is a better decomposition than
symbol-versus-value and it dissolves the false dichotomy: late binding and
first-class data are compatible, and the CLOS objection is about serialisation,
identity and coupling rather than about CLOS. It also makes the parameter
problem well-posed: two instances of one modifier need two addresses, which
package-qualified names cannot supply.

**3 (contracts).** Accepted and extended: the "transform" shape that a
propagating question would need is *the same thing* as a trait-transforming
modifier, so T1's and T3's questions meet here. The reviewer's per-modifier
preservation table is the right test shape and costs nothing to write.

**4 (selection).** Accepted with the correction above. T4 now asks what
operation needs which identity, rather than proposing a path of ids.

**5 (failure).** Accepted. The reviewer lacks one fact that constrains the
answer: evaluation happens on the publish path (`replan` from `arrange`,
`wm.lisp:563`; `fresh-plan` at `:556-561`), so "reject the triggering edit" is
unavailable for a rule failure until something evaluates at edit or config time.
And the empty-plan policy is deliberate and already documented in `replan`'s
docstring (`cell.lisp:263-266`). Which makes T5 a question about *when*
evaluation happens, not only about what happens when it fails.

**6 (provenance).** Accepted. Three levels, and the closure point is right: named
ordered descriptors containing predicates, with no predicate algebra until a
requirement asks for one.

**7 (testing).** Partly accepted. Coverage obligations keyed to semantic
distinctions is better than a mechanical per-generator rule, and it is already
the practice: `t/properties.lisp:1410`, `:1451`, `:1808` are reach properties
written beside the property they protect. ISSUE-024 is the exception that got
through. Recorded transcript replay and fault injection are the genuine gaps;
mutation testing is a backlog item, not an RFC commitment.

**8 (census).** Accepted, and RFC-004's claim is scoped accordingly. One
sequencing constraint the reviewer could not know: "which modules could be
expressed in ten lines of configuration" is unanswerable until `define-rule`
(IMP-105) and a chrome mechanism exist, so the census is answerable *after* the
questions it would inform are settled. That is not an argument against it; it
is an argument for running it twice.

**9 (pace).** Partly accepted. The RFC must identify and hydrate questions; it
should not carry a proposed shape for the seam. The three "constraints any
answer must satisfy" are evidence-derived and survive as constraints. The
proposed solution does not.

## The coupling

Point 1 and point 2 are one decision, and it should be taken once:

- If a policy layer is **not** a tree node, then two instances of one modifier
  live inside one container's rule expression, so instance addressing must be
  explicit and `rule-params-key` (`tree.lisp:318-321`) must change.
- If a policy layer **is** a tree node, instance addressing is free — params are
  per container already — and lineage semantics pay for it.

The first draft proposed neither explicitly; it proposed the second while
describing the first's benefits. T1 and T2 must be settled together, and the
reviewer is right that this deserves its own design exploration rather than an
RFC answer.

## Not challenged, and still standing

- "Expensive later" as the selection criterion.
- The nine-row list of what is already settled (RFC-004 §What is not in
  question), which the review did not dispute.
- The two corrections to XMonad's reputation (a thrown layout becomes `Full`;
  layouts are handed a float-pruned stack) — unchallenged, and re-checked in
  `rfc-004-research-xmonad-core.md`.
- Sequencing: rule identity before `define-rule`; propagation semantics
  documented before a wrapper exists.
