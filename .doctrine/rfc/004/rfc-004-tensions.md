<!--
Provenance: interpretation artefact for RFC-004 — the author's synthesis, not
observation. Eight inflection points, none decided. Each states the question,
the levers, the evidence (pointing at rfc-004-research-*.md), the cost of
getting it wrong, what would settle it, and — clearly marked — the author's
current leaning, which carries no authority and is expected to move.

This file exists to be argued with. A tension closes when an argument on
evidence kills the alternatives, not when a reading feels adequate.
-->

# Inflection points

Eight decisions RFC-004 does not take. Six are coupled; the couplings are
listed in §Reading order because they determine what can be settled in one
sitting.

The recurring failure mode these guard against is the one the review named:
identifying a smell and then locking a solution in the same breath. A tension
here is closed only when the losing options are *dead*, not merely unfashionable.

## T1 — Where does a policy layer live?

A composition like `(spacing 8 (mirror (master-stack :ratio 0.6)))` needs a
home. Three candidates, and they are not variations on one theme:

| Option | What it buys | What it costs |
|---|---|---|
| **A. A layer of a rule expression** — the container's rule is a composable value; `spacing` and `mirror` are layers inside it | the tree, lineage, selection, normalise and every direction question are untouched; composition is invisible to structure | the tree stops naming the policy, so the plan must report a composed rule; two instances of one modifier need explicit addresses (T2) |
| **B. A tree node** — a wrapper is a container with one child | per-instance params for free (params are per container); identity and position for free; composition is visible and shareable per node | every lineage consumer pays: `selected-lineage` resolves by level (`selection.lisp:40-53`), `:step` asks the immediate parent, `already-grouped-p` asks whether the parent is the root (`tree.lisp:544-556`); `normalise` must be told not to collapse it (`:830-834`) |
| **C. A slot on the container beside its rule** — `:policy`, `:chrome` | neither of the above costs | a second rule-shaped thing to define, document, persist, parameterise and explain; two mechanisms where one would do |

The reason B is not free is worth stating precisely: the tree already treats a
one-child container as a *compaction artifact*, not a policy site. `transparent-p`
exists solely to say "this collapses" (`rule.lisp:24-32`), so a wrapper node
must declare itself non-transparent and thereby break the one sentence that
explains what one-child containers are for.

One asymmetry is worth keeping in view: **membership** compositions are not
optional nodes. A leaf that mounts a context (IDE-024) changes children, so it
is structure by definition. Only *geometry* and *presentation* layers face the
choice at all.

**Settles it:** a worked design of one real layer (a mirror and a spacer) built
under A and under B, compared on: what `:step` from inside returns, what a
level-based selection does when the layer is added, what `show-tree` prints, and
what the save format gains.

**Cost of being wrong:** high. It writes into the save format, every rule's
traits, every direction handler's reach, and the plan's shape.

**Leaning (author, no authority):** A for geometry and presentation, B for
membership — with the kind declared, not inferred. The evidence that it is a
kind distinction, not a mechanism distinction, is that B's cost lands exactly on
membership semantics, which geometry layers never wanted.

## T2 — What is a rule's identity, and where do instance params live?

Today a rule is a symbol whose plist carries traits (`rule.lisp:43-48`) and a
container's params are keyed by the rule's **name** (`tree.lisp:318-321`) while
the save format qualifies it by **package** (`restart-state.lisp:606-610`). So
two same-named rules already share one params entry within a container, and two
instances of one modifier have no address at all.

The review's five-way split is the frame: definition, instance, expression,
registry, evaluation. Two of those are already load-bearing decisions:

1. **Registry or no registry.** A rule need not exist to be installed:
   `tree-set-rule` checks only `(check-type rule symbol)` (`tree.lisp:693-699`).
   A registry would let `set-rule` refuse an unknown rule and give a composition
   something to resolve *with*; it would also make "which rules exist" a
   question with an answer.
2. **Where instance params live** — a side table keyed by a path into the
   expression, or the expression carries them:

| Option | What it buys | What it costs |
|---|---|---|
| side table, keyed by expression path (`(:spacing 0)`) | serialisable; a container's settings for rules it is not currently using survive a switch — the behaviour DEC-207 bought | the key becomes a path, and paths must be stable under edits to the expression |
| params in the expression value | addressing is free and package collisions vanish with the side table | rule switching loses remembered settings unless the container stashes expressions |

**Settles it:** deciding what DEC-207's retention is actually *for*. If the
answer is "a user flips between two rules on one container and wants their
settings back", the side table stays and the key changes. If the answer is
"nobody does that", the value carries its params and the side table goes.

**Cost of being wrong:** high, and earlier than most: IMP-105 (`define-rule`)
hands this shape to every config author.

**Leaning (author, no authority):** the side table keyed by expression path,
because retention is a real property and a path is serialisable. But this
depends entirely on T1: under B, the key can stay a name with a container
supplying the instance, which is why T1 and T2 are one sitting.

## T3 — How does a composition declare its contract?

The review's table (spacing preserves, mirror transforms, capacity changes
visibility, decoration reserves, magnification may break non-overlap) is a
better statement of the problem than "derive the traits from the inner rule",
which was RFC-004's one-line answer and is not an answer.

The structural observation: a trait is a claim about *what a rule does to the
containers it places*. A layer changes that claim. So the frames are:

- **per-trait**: for each of the nine traits, does the layer preserve it,
  transform it, invalidate it, or introduce it (`rule.lisp:20-41`)?
- **per-guarantee**: which of SPEC-002's guarantees (partition, non-overlap,
  visibility, reserve fits) survive the layer?

And the unification worth testing: the "transform" shape that propagation would
need (pass a direction question inward, invert the answer) **is** a
contract-transformation of `move-edge`/`step`/`beside`/`entry`. If that holds,
`mirror` is one concept expressed twice, and T3 absorbs the transform axis
rather than adding a fourth propagation shape.

**Settles it:** writing the preservation properties for one layer (`mirror`) and
seeing whether they are statements about the trait list or about SPEC-002's
guarantees. Whichever vocabulary makes the properties shorter is the right one.

**Cost of being wrong:** medium and diffuse — every future layer, every layer's
tests, and the trustworthiness of `transparent-p`, `root-only-p` and the four
handlers.

**Leaning (author, no authority):** per-layer contract statements over the
existing trait list, plus the mirror/transform unification. No new trait
vocabulary until a layer needs one it cannot express.

## T4 — Which identity does a selection need?

The current selection is `(window, levels, tree, history)`, applying only when
window, tree and history are `eq` (`selection.lisp:16-38`), and resolving by
`nthcdr` over the lineage (`:40-53`). A container can alternately be selected by
identity through the outline (`:151-161`), but only when it lies on some
window's lineage.

RFC-003 already governs the vocabulary: realised occurrence is `(cell . window)`
(`rfc-003.md:72`), a root mounts at most once per cell (`:77`), separately
minted occurrence and mount ids are to be avoided (`:84`), and competing
candidates across mounts are resolved by presentation elision (`:118`).

The question the review forces is not "level or path" but **which operation
needs which identity**:

| Operation | Needs |
|---|---|
| Edit a structure (rotate, promote, swap, span) | a container identity, unambiguous within the tree being edited |
| Interact with a realisation (focus, outline, chrome, drag) | an occurrence: which cell, which mount, which container |
| Keep a selection across an edit | an identity that survives the edit — not a level, and not an occurrence key that the edit invalidates |

No single representation satisfies all three, which is why the review's split
into structural and occurrence selection is probably right and RFC-004's "path
of container ids" was probably wrong.

**Settles it:** enumerating today's selection-taking verbs and marking each with
one of the three rows above. If the marks cluster, one type suffices; if they
split, the split is the design.

**Cost of being wrong:** medium now, high once mounts (IDE-024) make two
realisations of one container ordinary rather than exotic.

**Leaning (author, no authority):** the operation decides the identity, and the
seat selection's tree-keyed occurrence-ness is the part worth keeping. Expand
IMP-058 rather than mint a parallel item.

## T5 — When is a plan evaluated, and what happens when it fails?

Two facts constrain any failure contract. Evaluation is on the publish path —
`replan` from `arrange` (`wm.lisp:563`), `fresh-plan` for the toggle
(`:556-561`) — so a failing rule is discovered *after* the edit that caused it.
And `replan` deliberately empties the stored plan before evaluating "so a
condition that escapes evaluation leaves it empty" (`cell.lisp:263-266`), with
`evaluate-cell` catching, warning and answering `(make-plan)` (`:238-253`).

The review offers four recovery policies (empty subtree, last good plan,
fallback rule, reject the triggering edit) and one contract: no silent loss of
access to live windows. The timing fact decides which are available where:

| Policy | Available today | Needs |
|---|---|---|
| Empty failed subtree | yes, cell-wide | — |
| Last known good plan | no | the plan kept on failure instead of cleared |
| Fallback rule | no | a rule to fall back to, and a trait to say so |
| Reject the triggering edit | no, for rule failures | evaluation at edit or config time |

**Settles it:** deciding whether validation is a *gate* (evaluate the affected
cell when a rule or config changes and refuse the change if it fails) or a
*repair* (evaluate at publish and contain). They are not exclusive: a gate
catches configuration errors, containment catches environmental ones. The open
question is what eager evaluation costs on the edit path and whether the edit
path can afford a plan evaluation at all.

**Cost of being wrong:** medium, but visible: every rule author, every config
rule, and the usefulness of `show-tree` as a diagnostic.

**Leaning (author, no authority):** gate at config and rule changes, contain per
container at publish, keep the last good plan rather than emptying, and carry
the failure in the plan so it can be shown. The empty-plan behaviour should
become a recorded decision rather than a docstring.

## T6 — How much explainability, and at what altitude?

The review's three levels — inspection, provenance, explanation — are a better
frame than "the plan is an explanation". What exists:

- the plan records the tree, area, style, history, floats, zoom, camera
  (`plan.lisp:30-53`), and one entry per container with its rect, reserve,
  content, visibility and **active child** (`:108-120`);
- a bad placement set names its rule (`plan.lisp:163-168`);
- `climb-answer` returns its respondent **and every caller keeps the tail**
  (`tree.lisp:226-238`; `resize.lisp:134`, `direction.lisp:240`,
  `drag.lisp:121`) — so the protocol is already provenance-bearing and nothing
  records it.

The open questions:

1. **Where does a provenance record live?** In the plan (visible to `show-tree`,
   disappears with the plan) or beside it (survives, costs memory, needs its own
   lifetime)?
2. **How is a respondent named?** A rule symbol names the *rule*; two containers
   of one rule are indistinguishable. Provenance needs the container, which the
   plan has (`:108-120`) — so the answer may be free.
3. **What represents an admission rule?** The review's named, ordered descriptors
   containing predicates, with no algebra until a requirement asks for one.

**Settles it:** one concrete question a user actually asks ("why is this window
here?"), answered on paper under each option. If two options answer it equally
well, take the cheaper.

**Cost of being wrong:** low now, high later — every verb after the choice has to
cooperate with whatever was chosen, and retrofitting provenance is what XMonad
never managed at all.

**Leaning (author, no authority):** provenance in the plan, keyed by container,
with the active-child history already there doing most of the work; descriptors
for admission rules; no predicate algebra.

## T7 — What is the test strategy's next increment?

The review's table is a better map than RFC-004's, with one correction: the
middle band is partly built. `t/fixtures/wm.lisp` supplies compositor stand-ins
and five headless suites drive the real `wm/` code. Reach properties are already
written beside the properties they protect (`t/properties.lisp:1410`, `:1451`,
`:1808`).

So the gaps are narrower and more specific:

| Technique | Status |
|---|---|
| Pure properties, generator reach | practice; ISSUE-024 is the exception |
| Metamorphic | unexplored — and cheap where equivalent operations exist |
| Stateful sequences | practice |
| Recorded transcript replay | **absent**: the stand-ins exist, capturing a session and replaying it does not |
| Fault injection | **absent**: T5's contract has no test |
| Headless compositor | practice |
| Mutation testing | unexplored; a backlog item, not a commitment |

**Settles it:** whether T5 is answered. Fault injection has no meaning until
there is a failure contract to verify, and transcript replay is only worth its
cost once the protocol surface is what is being changed.

**Cost of being wrong:** low per technique; the risk is the opposite, spending a
slice on a harness no open question needs.

**Leaning (author, no authority):** fix ISSUE-024; add metamorphic properties
where equivalent operations already exist; defer replay and fault injection
until T5 and the mount work make them load-bearing.

## T8 — What is the extension surface, asked as a product question?

The review is right that RFC-004's "little else to learn from contrib" was
scoped to eight modules of roughly two hundred, and that having the machinery to
express something is not the same as having found what to express.

The census it proposes is the right instrument. One sequencing constraint it
could not know: "which modules could be expressed in ten lines of configuration"
presupposes `define-rule` (IMP-105) and a chrome mechanism, so the first pass
can only classify and count — the second pass, after T1/T2 and IMP-105, measures.

**Settles it:** nothing in this RFC. It is a product question that feeds the
others: a module that cannot be expressed at all is a missing *kind* of
extension, which is exactly the vocabulary T1 and T3 are being asked to fix.

**Cost of being wrong:** low — it is research — but it is the cheapest evidence
available about whether T1's answer is the right *shape*, not merely the
consistent one.

**Leaning (author, no authority):** run the classification pass now, the
expressibility pass after IMP-105, and let the census's "cannot be expressed"
column feed T1 and T3.

## Reading order

Six of the eight are coupled, and the couplings decide the sitting:

- **T1 + T2, one sitting.** Layer-or-node decides whether instance addressing is
  a new problem (layer) or a free one (node). Answering either alone produces a
  design that contradicts the other.
- **T3 after T1.** A contract transformation is a property of a layer; where
  layers live changes what a layer may claim.
- **T5 + T6, one sitting.** The failure record is a provenance record; choosing a
  recovery policy without a place to record it produces a silent one.
- **T4 independently.** It is about existing code, needs no new mechanism, and is
  the one tension a reviewer can settle by enumeration alone.
- **T7 anytime, T8 after IMP-105.**

Nothing here is a plan. Each tension closes when an argument on evidence kills
its alternatives; a tie is a signal to gather evidence, not to prefer the
familiar shape.
