<!--
Provenance: research artefact for RFC-004 (Evidence, adversarial/constructive).
Received 2026-12-09 from the same separate agent harness that wrote
rfc-004-critique-web-reviewer.md, in response to the same prompt that produced
T9's diagnosis. It states its own scope: it read `tree-move` on GitHub but could
not retrieve this RFC's folder, so its line-level reading is thinner than the
in-tree research and its proposal is exploratory. Reproduced in substance and
order, unsmoothed. Adjudication is in the RFC author's synthesis; nothing here
is decided.
-->

# Proposal: behaviour as policy (the third axis)

## 1. The missing axis

The observation is endorsed and ranked higher than the rule-composition question
in RFC-004: orrery "can describe how the world is organised, but cannot yet
independently describe how the world should respond to an intention."

A programmable WM should support composition of three things: **structure**
(what belongs where), **presentation** (how that structure is realised) and
**behaviour** (how that structure responds to operations and changing
circumstances). The third "is not merely a collection of commands implemented
against the first two. It is itself a domain of policy."

The problem is then named precisely: `tree-move` already delegates to
rule-specific `:step`, `:entry` and `:beside` handlers, so there is some
inversion of control, but the command still owns the sequence — attempt a step,
maybe enter a sibling, climb, wrap the root, otherwise nothing — and `wrap-root`
consults rule axis and root-only traits to decide whether it applies. "The
individual decisions are extensible; the composition of those decisions is
not." The architecture "has effectively hardcoded one interpretation of what
*move left* means, while allowing rules to answer certain questions within that
interpretation."

## 2. Intent, policy, mechanism

| Kind | Example | Meaning |
|---|---|---|
| Intent | Move this window left | A desired outcome |
| Policy | Escape the current group if movement is exhausted | An interpretation of intent |
| Mechanism | Detach child, insert beside ancestor | A precise model transformation |

"The mechanism should be unambiguous. The intent needn't be." Six legitimate
readings of move-left at the edge of a master-stack: refuse; cycle to the
opposite side; leave the master-stack for an adjacent container; create a new
horizontal arrangement enclosing the master-stack; move to another cell or
output; float the window. "None is universally correct. They express different
models of desktop interaction."

Sketched shape:

```
(interpret intent model environment policy)   ; => decision
(apply-decision model decision)               ; => new model
```

"The command becomes a constructor of intent rather than an implementation of
behaviour. The policy interprets intent; the model supplies the vocabulary and
guarantees of legal edits." This is said to establish "an attractive boundary
for testing, debugging, previewing and explaining commands."

## 3. Behaviour as a compositional expression

It is proposed that the present behaviour could be written as configuration
rather than code in `tree-move`:

```
(define-policy default-movement
  (first-applicable
    (step-within-parent) (enter-neighbour) (escape-to-ancestor)
    (wrap-root) (stay)))
```

against a bounded variant ending in `(cycle-within-parent)`, and a spatial one
whose tail is `(move-to-adjacent-cell)` and `(move-to-adjacent-output)`. "These
are not three new movement implementations. They are three compositions of
shared semantic operations."

A candidate combinator vocabulary: `first-applicable`, `sequence`, `when`,
`within`, `require`, `transform`, `delegate`, `prefer` — with the caveat that
they should not all be implemented speculatively; "their significance is that
they operate on behaviour, rather than geometry or tree structure."

## 4. Don't make the layout rule responsible for everything

"there is a danger in simply inverting the existing dependency and asking layout
rules to implement all commands." A master-stack knows its local topology —
adjacency, which directions admit insertion, ordering, meaningful resize — but
not whether leaving is desirable, whether another output should be considered,
or whether the context permits structural edits.

Four sources of policy are proposed:

| Scope | Example responsibility |
|---|---|
| Layout | Local adjacency, ordering, insertion, resize |
| Container | Boundary behaviour, admission, locking |
| Context | Cross-container movement, membership, selection |
| Session | Output traversal, global defaults |

"A layout provides the local semantics; a behavioural policy decides how to use
them." The RFC's claim-up dispatch is then reframed: "Claim-up is not merely a
convenient implementation of dispatch: it is itself a particular **resolution
strategy**." Others: descending into a neighbour, traversing a context
relationship, transforming a direction through a mirrored layout. Rather than a
universal message bus, "make those strategies available as explicit
combinators."

## 5. An algebra of desktop operations

Operations have structure independent of the entities they operate on. A
candidate inventory of semantic families — navigation (step, enter, ascend,
escape, traverse), selection (select, extend, narrow, restore), membership
(attach, detach, transfer, share), ordering (precede, follow, promote,
exchange), structure (group, wrap, dissolve, extract), presentation (resize,
reveal, conceal, zoom), context (activate, suspend, compose, switch) — with the
warning that "not every operation in this table is necessarily primitive.
Discovering which ones are, and which can be derived from others, is part of the
design exercise."

Laws are proposed rather than a bag of verbs:

- a declined operation leaves the model unchanged;
- a mirrored directional operation corresponds to the original under reflection;
- moving an occurrence preserves the underlying entity unless told otherwise;
- a sequence of edits is committed as a whole or rejected;
- navigation does not change membership.

"These laws become both extension contracts and property-testing
opportunities." Prior art is algebraic effects and handlers — the distinction
between operation syntax and contextual semantics is applicable, the machinery
is not.

## 6. Dynamic containers

A container could define "a relationship whose current extension is an ordered
collection of children":

```
(container :members (windows-associated-with-project :orrery)
           :order-by (descending last-interaction)
           :layout (master-stack))
```

and variants over doctrine workable slices, or zmx sessions awaiting input.
"The desktop becomes a live projection of relationships between entities, not
merely a persistent record of where windows were manually placed." Three
composable policies — membership, ordering, arrangement — plus a fourth, easily
overlooked: how operations against that projection are interpreted.

## 7. The view-update problem

If a container is ordered by most recent interaction, and a window is manually
moved to the front, what does that operation mean? Modify the interaction
history; override the ordering temporarily; pin it; switch to manual ordering;
refuse? If a terminal is dragged out of a container populated from doctrine
relationships, does that change the doctrine graph, exclude the terminal from
this view, or change nothing?

"This is the classic database *view-update problem*, also studied in
bidirectional programming and lenses. Deriving a view is straightforward.
Interpreting an edit to that view is a separate policy." The recommendation:
give every derived membership or ordering policy an explicit account of the
operations it supports and how they translate back into authoritative state, and
accept read-only projections as a legitimate starting point.

## 8. Environmental changes and user actions

Both may lead to policy evaluation:

```
(move :left :subject selected-occurrence)
(observed :window-urgency-changed :window w)
(observed :doctrine-graph-changed :project p)
```

"The first expresses intent; the others report facts. They are not semantically
interchangeable, but all may lead to policy evaluation and model transitions."
Critically, "the policies need not perform IO themselves. External integrations
supply observations; policy evaluation operates against snapshots." That
preserves determinism and makes integrations simulable.

Traps named: feedback loops (focusing changes order which changes focus);
instability (windows rearranging while the user navigates); conflicting
authority (manual versus derived membership); unbounded evaluation (one policy
change triggering another); stale observations. Dynamic policy "should probably
distinguish continuous recomputation, event-triggered recomputation and explicit
refresh", with incremental view maintenance as prior art whose computational
sophistication is probably unnecessary at first.

## 9. Where this could get out of hand

Three resistances: a universal constraint solver ("explicit alternatives and
deterministic composition are likely sufficient"); making everything an intent
("an Emacs integration that knows exactly where it wants to insert a window
shouldn't have to negotiate with a spatial movement policy"); and "designing a
grand algebra before discovering its operands — audit actual operations, their
existing interpretations and their variation points. Derive the abstraction from
those rather than inventing an elegant language in search of a problem."

## 10. What to investigate first

| Exercise | What it establishes |
|---|---|
| Decompose existing directional movement | whether present semantics can be expressed as composable policies without behaviour changes |
| Express three substantially different movement policies | whether the composition mechanism provides genuine leverage |
| Design one dynamically ordered container supporting manual interaction | whether the same conceptual model works for derived structures |

Then repeat for selection and context navigation, looking for genuinely shared
abstractions. "The success criterion is not fewer lines of implementation. It's
whether adding a new **interpretation of an existing operation** requires
neither modifying that operation nor implementing a new layout."

Working hypothesis, stated as such:

> Orrery models entities and relationships, derives their presentation, and
> interprets operations against them through composable contextual policies.
> Both presentation and behaviour are first-class, replaceable interpretations
> of the model.

Which would make this "a rather more ambitious proposition than an extensible
hierarchical tiling WM" — "a natural extension of the graph-oriented thinking
behind Doctrine, rather than an unrelated experiment."
