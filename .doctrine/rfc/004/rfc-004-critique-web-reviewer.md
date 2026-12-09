<!--
Provenance: research artefact for RFC-004 (Evidence, adversarial). A review of
the first draft of RFC-004, received 2026-12-09 from a separate agent harness
in a separate context, with no access to orrery's source. Its implementation
claims therefore rest on this repository's own research reports
(rfc-004-research-orrery.md, rfc-004-research-xmonad-core.md,
rfc-004-research-xmonad-contrib.md) rather than independent reading, and the
reviewer says so. Reproduced here unedited in substance and order; the RFC
author's bracketed insertions mark the quoted excerpts the reviewer refers to.
Adjudication is in rfc-004-disposition.md — none of it is here.
-->

# Review of RFC-004 (first draft)

The reviewer's opening assessment: the analysis is more useful than the survey
that prompted the RFC, because reading the implementation turned a broad
architectural comparison into a narrow set of consequential design questions.
The "expensive later" selection criterion is singled out as the framing to
retain, on the grounds that for a WM intended to be extensively programmable,
premature commitments in the configuration API, persistence schema and
extension contracts are more dangerous than shortcomings in internal
implementation. Several conclusions are then challenged.

## 1. Rule composition is the right problem; the proposed solution is premature

The most consequential finding is accepted: a rule is a symbol with globally
associated traits while parameter storage is keyed by an unqualified name,
which makes independently parameterised compositions awkward and introduces an
existing package-name collision.

The challenge is to this assertion:

> a wrapper is a container with one child

A structural container and a policy wrapper have different semantics.
Consider:

```
(spacing 8
  (mirror
    (master-stack :ratio 0.6)))
```

If each wrapper is a structural container, does it participate in selection and
ancestor traversal, structural editing and promotion, focus history, container
identity and shared contexts, directional question resolution? If not, "it
isn't really a structural container. You've introduced a second kind of
hierarchy while representing it as the first."

Three independent structures are proposed: structural hierarchy, policy
composition, and realised presentation need not have the same topology. "A
policy expression should be capable of being hierarchical without introducing
additional nodes into the window tree." This is named as the central design
question to send back to the architect.

## 2. Separate rule definition from rule instance

The RFC frames the problem as symbol versus value. A more useful distinction is
between definition, instance and composition:

| Concept | Responsibility |
|---|---|
| Rule definition | Named, reloadable implementation and contract |
| Rule instance | Reference to definition plus instance parameters |
| Rule expression | Composition of instances |
| Registry | Resolution, discovery, validation |
| Evaluation | Interpretation of an expression into a plan |

This permits symbolic late binding while still allowing rules to be first-class
data, and avoids making the choice between CLOS and live redefinition a false
dichotomy: CLOS supports live class and method redefinition, and the actual
concern is serialisation, identity and coupling to implementation objects.

Parameter addressing is called out as deserving particular attention: a
composite containing two instances of the same modifier must be able to address
their parameters independently. Qualifying symbol names by package fixes the
current collision but does not solve that more general problem.

## 3. Derived traits need a more rigorous treatment

The RFC proposes computing a composition's traits from its inner rule. That is
necessary but insufficient: different modifiers preserve, transform, invalidate
or introduce different traits.

| Modifier | Effect on traits |
|---|---|
| Spacing | Preserves directional semantics |
| Mirror | Transforms directional semantics |
| Capacity limit | Changes visibility guarantees |
| Decoration | Introduces reservation requirements |
| Magnification | Potentially invalidates non-overlap guarantees |

The suggestion is to investigate treating modifiers as **transformations over
rule contracts**, not merely transformations over rectangles, with the
consequence for testing that each modifier should have properties describing
what it preserves, independently of the particular rule it wraps.

## 4. The selection proposal needs reconciling with RFC-003

The claim that an id remains unambiguous when a shared container appears twice
is true of structural identity but not occurrence identity. A path of container
IDs does not necessarily resolve that either: two realisations of the same
mounted root can contain identical structural paths. The distinction between
structural identity and realised occurrence identity needs to remain
authoritative here.

Two operations are distinguished, illustratively rather than as proposed
schemas:

```
;; Editing a structure
(structural-selection root-id container-id)

;; Interacting with a realisation
(occurrence-selection cell-id root-id container-id)
```

The important thing is that the operation determines which kind of identity it
needs.

## 5. Error containment is a policy decision, not just an exception boundary

The finding that a bad rule empties an entire cell is called probably the most
immediately actionable. But isolating failure to a container still leaves the
question of what happens to its windows. Recovery policies:

| Policy | Consequence |
|---|---|
| Empty failed subtree | Windows disappear |
| Last known good plan | Potentially stale geometry or membership |
| Fallback rule | Continued usability with altered semantics |
| Reject triggering edit | Preserves prior valid model where possible |

These are not mutually exclusive. Rejecting an invalid configuration change is
preferable to recovering from it, but a rule can also fail following an
otherwise legitimate environmental change. A general failure contract is
proposed: **no silent loss of access to live windows as a consequence of policy
evaluation failure.** The plan should carry structured diagnostics regardless of
recovery strategy.

## 6. Explainability: provenance rather than introspection

An inspectable plan tells you what was decided, not necessarily why. Three
levels are proposed:

| Level | Question |
|---|---|
| Inspection | What is the current state? |
| Provenance | Which policy produced this decision? |
| Explanation | Why did that policy produce it? |

For admission rules, named and ordered rule descriptors containing callable
predicates are held to be sufficient initially. "There is nothing inherently
wrong with closures; the problem is relying on anonymous functions as the
entire representation of policy." A predicate algebra should not be designed
merely for explainability until there are concrete requirements for one.

## 7. Testing: the most transferable finding

The observation that XMonad's generators omit floating windows is called
excellent, and is taken as exposing a fundamental weakness of property-based
testing: the generator silently defines the domain over which correctness has
been established.

A reach property for *every* generator is not prescribed. The prescription is
coverage obligations for **every consequential semantic distinction**, with a
wider strategy:

| Technique | What it establishes | Relative cost |
|---|---|---|
| Pure properties | Model invariants | Very low |
| Generator coverage obligations | Relevant states are exercised | Very low |
| Metamorphic tests | Relationships between equivalent operations | Low |
| Stateful generated sequences | Interaction correctness | Low |
| Protocol transcript replay | Correctness at the River boundary | Low–medium |
| Fault injection | Recovery and containment | Low–medium |
| Headless compositor integration | Actual protocol behaviour | Medium |
| Full desktop E2E | Observable user experience | High |

"The interesting unexplored territory is the middle of that table." A harness
that exercises the actual `wm/` machinery against a simulated compositor, with
recorded protocol events and assertions over emitted requests, is held to offer
substantially more confidence than pure model tests without most of the expense
of E2E testing. For an agent-developed WM, mutation testing of the model and
generators is suggested as a measure of test quality: deliberately breaking an
invariant and discovering whether the suite notices.

## 8. What the research leaves unexplored

The conclusion that there is only one missing architectural mechanism is called
plausible; the conclusion that there is little else to learn from contrib is
called less well supported. The distinction drawn: possessing the architectural
machinery to express something is not the same as having discovered the useful
things to express with it.

A separate, product-oriented census of contrib is proposed:

- Which interaction patterns have endured?
- Which modules duplicate one another because the underlying abstractions are
  inadequate?
- Which modules could be expressed in ten lines of Orrery configuration?
- Which cannot be expressed at all?

That would make an empirical test of orrery's extension surface rather than
another architecture exercise.

## Recommended disposition (the reviewer's own)

| Proposal | Recommendation |
|---|---|
| Rule instances and parameter identity | Prioritise before `define-rule` |
| Policy composition | Investigate without assuming structural containers |
| Derived traits | Specify contract transformations |
| Propagation semantics | Document now |
| Selection paths | Reconcile with occurrence identity first |
| Failure containment | Prioritise; specify recovery semantics |
| Named admission rules | Establish before implementation |
| Generator reach | Generalise to semantic coverage obligations |
| Zippers, message bus, event sourcing | Leave alone |

The reservation, in the reviewer's words: the RFC "moves rather quickly from
identifying a genuinely missing seam to proposing how that seam should be
implemented." The recommendation is to accept the problem analysis, retain the
sequencing argument, and commission a focused design exploration of **rule
identity, instantiation, composition and contract propagation** before
accepting any architectural solution.
