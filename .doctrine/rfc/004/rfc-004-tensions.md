<!--
Provenance: interpretation artefact for RFC-004 — the author's synthesis, not
observation. Ten inflection points, none decided. Each states the question,
the levers, the evidence (pointing at rfc-004-research-*.md), the cost of
getting it wrong, what would settle it, and — clearly marked — the author's
current leaning, which carries no authority and is expected to move.

This file exists to be argued with. A tension closes when an argument on
evidence kills the alternatives, not when a reading feels adequate.
-->

# Inflection points

Ten decisions RFC-004 does not take, and all but T4 are coupled; the couplings
are listed in §Reading order because they determine what can be settled in one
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

**Closed 2026-12-09 (user: "agree").** A selection's identity is structural: a
container id within the tree being edited. An occurrence identity is added
when one container can be realised twice, which is IDE-024, and not before.
Killed on evidence: "both identities now" (the enumeration below; no command
needs to know where a container is shown). Kind: current code and path. It
says nothing final about the ideal once IDE-024 exists; that work reopens the
question with a second realisation to test against. Lands as IMP-058 (naming
only) and a note on IDE-024; no spec change. The text below is kept as the
record of how it was argued.

The current selection is `(window, levels, tree, history)`, applying only when
window, tree and history are `eq` (`selection.lisp:16-38`), and resolving by
`nthcdr` over the lineage (`:40-53`). A container can alternately be selected by
identity through the outline (`:151-161`), but only when it lies on some
window's lineage.

RFC-003 already governs the vocabulary: realised occurrence is `(cell . window)`
(`rfc-003.md:72`), a root mounts at most once per cell (`:77`), separately
minted occurrence and mount ids are to be avoided (`:84`), and competing
candidates across mounts are resolved by presentation elision (`:118`).

**Corrected 2026-12-09** (composition with RFC-003). The lines cited above are
RFC-003's brief. Its Outcome dropped layout roots and replaced mounts: overlays
are display layers shown through floats (IMP-114) and tiled composition is a
leaf in a tree (IDE-024). The `(cell . window)` key stands (Decision 1). So
"which mount" below reads as which layer, and under IDE-024 which host leaf.
The code this tension meets first is IMP-113, which changes the tree a
selection is resolved against, and then IMP-093, which gives a cell several
trees.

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

### The enumeration (2026-12-09)

Every verb that reads, uses or keeps the seat selection, read against source.
Gathered by a delegated read; the citations the findings rest on were checked
by hand. The tension stays open: this is the evidence it asked for. E is "edit
a structure", R "interact with a realisation", K "find it again after the
edit".

| verbs | through | needs | afterwards |
|---|---|---|---|
| `select-parent`, `select-child` | `change-selection` | a level only | level moved, clamped (`moved-selection`) |
| `focus-next-sibling`, `focus-previous-sibling` | `focus-sibling` | R | re-found, `selection-of` the sibling |
| `rotate-*`, `mirror`, `equalise`, `adjust-left-max`, `cycle-rule`, `cycle-root-rule`, `set-rule` | `edit-selected-container` | E+K | kept by level arithmetic (`selection-after-edit`) |
| the same rule verbs with an explicit target | `edit-command-container` | E | void, by its docstring |
| `swap-*`, `promote`, `demote`, `move-*`, `grow-*`, `shrink-*` | `edit-selected-item` | E+K | re-found, `selection-of` the item (DEC-176) |
| `unwrap` | `edit-through-seat-selection` | E+K | re-found **by container id** (`selection-after-unwrap`, `selection.lisp:158`) |
| `carry-to-*-context` | `carry-item`, `outline-arrived` | E+K, across two cells | re-found in the destination (`arrived-selection`) |
| `move-to-*-context` | `move-item` | E | void |
| `swap-last`, `group` | `edit-focused-window` | do not read it | void: the tree is no longer `eq` |
| `toggle-floating` | `toggle-floating-in-context` | does not read it | set to nil (`context.lisp:281`) |
| render | `outlined-container`, `selection-outline` | R | read only |

Not found: any read of the selection in the drags or in click-to-focus.

What it shows:

1. **The marks cluster.** Every command that needs a container needs it as
   structure, and most must find it again after their own edit. One reader
   needs a realisation: the outline, which finds the container's entry in the
   plan by `eq` on the container object (`chrome.lisp:586`). By this tension's
   own test, one type suffices today, and it is structural. An occurrence
   identity has no consumer until one container is realised twice (IDE-024).
2. **Four ways to find it again.** Level arithmetic, `selection-of`, container
   ids, and `arrived-selection`. Each was added for the edit that needed it.
   The newest, `unwrap`, reached for ids because level arithmetic could not
   survive a collapse above the parent.
3. **The voids are decided, not accidents.** DEC-069 makes a selection valid
   only while the cell's tree is `eq` to the tree it was taken in, so that a
   window-level command voids it "with no per-command rule". DEC-083 adds the
   focus history, so any focus change voids it. CPT-005 gives the transient
   kind the policy "void". So naming the container by id (IMP-058) is two
   changes that can be taken apart: *how* a selection names its container, and
   *when* it is valid.
4. **What RFC-003 presses on is the tree check, not the lifetime.** IMP-113
   changes which tree a selection is resolved against and IMP-093 gives a cell
   several. The `eq` tree does two jobs in DEC-069: it says which tree, and it
   says nothing has been edited. An id can do the first. The second is a
   lifetime rule, and whether to keep it is a separate question.

**Ruled (user, 2026-12-09; path).** IMP-058 changes naming only; DEC-069 and
DEC-083 stand. The lifetime question is IDE-028, to be tried live once the
selection is named by id. The enumeration kills "both identities now"; what is left is "structural
now, an occurrence identity when one container is realised twice (IDE-024)",
and the tension closed on that the same day (see its head).

## T5 — When is a plan evaluated, and what happens when it fails?

**Closed 2026-12-09 (user: "agreed").** Validation is both a gate and a
repair. A rule or param change that makes the layout fail to evaluate is
refused (IMP-123). A failure no edit caused is contained per container by a
fallback rule, and the plan carries the failure (IMP-124). Kind: the ideal;
nothing is built and both items are unscheduled. Killed on evidence: "the edit
path cannot afford an evaluation" (measured below, and `focus` already pays
it); "last known good plan"; blanking. Left open on the items, not on the
tension: whether every tree edit is gated (IMP-123); which rule is the
fallback and what happens to a failure outside a rule (IMP-124). SPEC-002's
trust in rule authors needs amending when either is built. For T6: the
failure record lives in the plan, on the container's entry; that answers T6's
first question for failures only. The text below is kept as the record of how
it was argued.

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

### The price (2026-12-09)

Measured against the model: `rfc-004-t5-timing.lisp`, the second thing in this
folder that was executed. Microseconds per call, on a 2560 by 1440 area with
the zero style; SBCL 2.6.9, Ryzen 9 9950X. Written by a delegate; the method
was read and the script re-run by hand. The delegate's first table ran two
columns together and read a hundred times too high; corrected before quoting.

| tree | windows | `evaluate` | `tree-move` | `normalise` |
|---|---|---|---|---|
| flat share-h | 10 | 2.0 | 0.65 | 0.15 |
| flat share-h | 100 | 21.6 | 4.8 | 1.3 |
| master-stack | 10 | 2.0 | 0.46 | 0.15 |
| master-stack | 100 | 22.9 | 2.8 | 1.3 |
| share-h and share-v nested to depth 5 | 10 | 9.0 | 2.7 | 1.8 |
| the same | 30 | 44.6 | 6.9 | 5.7 |
| the same | 100 | 158 | 6.3 | 4.7 |
| tabbed | 100 | 14.4 | 4.8 | 1.3 |

What it shows, and what it does not:

- **The edit path can afford an evaluation.** The worst row is 0.16 ms, a
  hundredth of a 16.7 ms frame, at a window count no cell reaches. An
  evaluation costs three to twenty-five times the edit before it; both are
  far below anything a person can feel.
- **It is already paid.** By DEC-032 every directional `focus` and every
  `group` evaluates a fresh plan when it runs (`commands.lisp:520`), and the
  drags and the float toggle do the same. A gate would add to `move` and
  `set-rule` the cost `focus` already carries on every press.
- **So "reject the triggering edit" is available**, for rule failures too,
  with no new timing risk. That kills the reading of the table above in which
  the gate is unaffordable. It does not choose among the policies.
- Limits: one fast machine; the model's `evaluate` only, without floats, the
  camera or chrome; the zero style, so a tabbed container reserves nothing;
  shipped rules only. A user's rule can be as slow as it likes, and a gate
  then runs it once more per edit.
- Not found: any decision record for emptying the plan on failure
  (`cell.lisp:244-253`, `:263-269`). It is behaviour by docstring, as the
  leaning says. RSK-002 is a recorded instance of the failure a gate would
  have refused: a float `:ratio` set at the REPL made every master-stack
  evaluation fail.

**Ruled (user, 2026-12-09: "agreed"; ideal).** When a rule or param change
makes the layout fail to evaluate, the change is refused and the tree stays as
it was. Containment at publish stays for failures no edit caused. Filed as
IMP-123. Not ruled: whether every tree edit is gated; what containment does
with the stored plan; the other policies in the table above. The tension stays
open on those.

**Ruled (user, 2026-12-09: "yes, agreed"; ideal).** A container whose rule
fails is laid out by a fallback rule, and the plan records the failure, in
place of blanking the cell. Filed as IMP-124. Killed on evidence: "last known
good plan", this section's own leaning. After a window arrives the old plan
lacks it, and after one closes the old plan still holds it; those are the
failures left once the gate exists. Emptying, of the cell or of the subtree,
loses access to live windows, which is the contract this tension set.

So of the four policies in the table: reject the triggering edit (IMP-123) and
fallback rule (IMP-124) are taken; empty and last-good are dead.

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

**The ceiling is the type.** An explanation cannot distinguish what the value
does not. `edit-tree` hands an edit function's result to `edited-tree` and keeps
the tree (`cell.lisp:115-123`), so every operation's account of what it did — or
refused to do — is discarded at one boundary; `tree-move` returning `TREE` is the
instance of it, not the disease. That puts this tension in order behind T9:
inspection is available today, provenance needs the plan written by something
that knows why, and explanation needs operations whose return values can carry a
reason. IDE-009's rule that drawn names must be typeable is the same principle at
the other end of the wire — a name must survive being drawn; a reason must
survive returning.

**Narrowed 2026-12-09** (T9's audit, dispute 3; ISS-029). The boundary discards
nothing an edit offers, and a second value already crosses it in a closure. The
ceiling is each edit function's return. So provenance is ordered behind each
operation returning an account, one at a time, not behind a redesign. This is a
statement about the code and the near-term cost, not about the ideal shape.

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

**Closed 2026-12-09 (user: "agree").** Three increments and two deferrals.
(1) Fault injection lands inside IMP-123 and IMP-124, as their tests: a rule
that fails on demand, one shared fixture. (2) A totality property, no
operation signals for any generated tree and subject, containers included:
IMP-125. (3) There-and-back properties lifted from the example tests:
IMP-126, ranked below IMP-125. (4) Transcript replay is deferred until the
protocol surface is what is changing. (5) Mutation testing is deferred with no
trigger. Kind: path; it ranks work and claims nothing about an ideal test
strategy. Killed on evidence: "defer fault injection" (T5 closed) and "a
harness slice first" (the two items carry it). The text below is kept as the
record of how it was argued.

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

### What changed since this was written (2026-12-09)

- **T5 closed**, so fault injection has a contract: a rule or param change
  that breaks evaluation is refused (IMP-123), and a rule that fails at
  publish gives its container a fallback rule and a record in the plan
  (IMP-124). The tests of those two items *are* the fault injection: a rule
  that fails on demand, as one shared fixture (STD-003). No harness is needed
  ahead of them.
- **ISS-024 is resolved** (fixed), so the one named exception to generator
  reach is gone.
- **"Metamorphic: unexplored" was too strong.** The relations exist as
  examples, not as properties over generated trees:
  `tree-move-the-same-hop-again-undoes-it` and
  `moving-the-wrapped-item-back-is-an-ordinary-move` (`t/direction.lisp`),
  `a-drag-past-the-minimum-share-and-back-restores-the-start-tree`
  (`t/drag.lisp`), `float-window-...-and-unfloat-window-moves-it-back`
  (`t/cell.lisp`). `t/properties.lisp` holds 46 tests; none states a
  there-and-back relation.
- **A gap this RFC's own work exposed.** ISS-029's fix passed its tests and
  left a crash: `tree-move` on a container holding every window. The tests
  covered the cases the brief listed. No property says an operation never
  signals for any generated tree and subject. `directional-moves-keep-the-windows`
  moves windows, not containers.
- Transcript replay and mutation testing: nothing has changed. The protocol
  surface is not what is being changed.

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

## T9 — Should an operation construct an intent for a policy to interpret?

`commands.lisp:3-9` claims the boundary: "Placement is decided in the model
(ADR-003): these only gather the inputs and apply the result." The claim holds.
`move` is six lines and knows nothing; `tree-move` decides
(`direction.lisp:271-300`). So the seam is real, and its altitude is the model:
**the individual decisions are extensible, their composition is not.** `:step`,
`:beside`, `:entry` and `:move-edge` are each answered by the rule or by a
default handler (`rule.lisp:68-76`, `direction.lisp:43-60`); the cascade that
orders them is a literal `or`.

The exhibit, before any audit — four operations, four answers to one question:

| operation | when the premise fails | feedback |
|---|---|---|
| `move` | `wrap-root`, else return `TREE` (`direction.lisp:271-300`) | none |
| `focus` | nothing; geometric, same layer only (`neighbour.lisp:48-55`) | none |
| `split` | stores an intent, fulfilled at manage time (`commands.lisp:524-531`, `cell.lisp:222-235`, used at `context.lisp:242`) | none, and none when the intent lapses |
| `group` | refuses a root-only rule (`commands.lisp:533-546`) | warns (`commands.lisp:49-51`) |

Each is defensible alone. Together they are four dialects of "what if the premise
fails", one of which speaks.

The vocabulary now on the table, from two rounds of adversarial review — neither
authoritative, both to be argued with:

- **Three stages.** Premise generates candidates, admissibility filters them,
  resolution selects one. The third stage is a *strategy* — first-applicable,
  cycle, refuse — not a preference weighting, which would import the constraint
  solver both reports reject.
- **Three strengths, orthogonal to scope.** Invariants (the model's guarantees:
  partition, non-overlap, reserve fits) are unliftable; constraints
  (`root-only-p`, the axis check in `wrap-root`) are liftable by an explicit
  `force`; resolutions are selectable. Without the distinction, composition
  degenerates into a precedence contest between scopes.
- **Four scopes.** Layout, container, context, session. Origin, not authority.
- **Four moments.** Command, manage, publish, observation. A shared evaluator is
  not shared semantics: a deferred intent has a lifecycle — create, apply,
  fulfil, cancel, expire — that a derived presentation does not.

**Open questions:**

1. **What does an operation report when it does nothing?** `tree-move` returns
   `TREE` unchanged for two different reasons: no candidate at any ancestor, and
   a structural outcome the root rule's traits refuse (the axis forbids the wrap,
   or the rule is root-only). A caller cannot tell a full container from a
   refused one, no policy could prefer one over the other, and T6 has no slot to
   fill — while `climb-answer` returns its respondent and every caller keeps it
   (`tree.lisp:226-238`). `group` already warns, so the precedent for loud
   refusal exists. Filed as ISS-029; the fix is small, its *vocabulary* is this
   tension's. And the ceiling is the return type rather than the reporting
   mechanism: `edit-tree` keeps the tree and drops the edit function's account
   (`cell.lisp:115-123`), one boundary for every operation — the same principle
   as IDE-009's typeable names, at the other end of the wire.
2. **Where does the cascade live, and may config reach it?** `*entry-policy*` is
   an exported special variable (`commands.lisp:30-35`) — the only policy value a
   config can set today. Whether the outcome cascade joins it, and in what shape,
   is the audit's result rather than a design decision taken in advance.
3. **Do the four scopes exist, or are they four wishes?** Nothing today
   distinguishes "the container forbids it" from "the session prefers
   otherwise". A grid cell is either occupied by a mechanism or it is a name.
4. **What is the smallest interface change that keeps T10 from costing a
   rewrite?** Membership edits already funnel through one functional constructor
   (`replace-children`, `tree.lisp:342`; no `setf` on children anywhere under
   `src/model` or `src/wm`), so "do not assume displayed membership is writable"
   is a documented invariant rather than work.

**Settles it:** the audit — six cases across the four operations (move outside
the root; move into a full container; move to a window in another cell; focus at
an edge; `group` with no neighbour; `split` at a boundary), each classified by
stage, scope and strength, producing a filled scope × stage grid rather than a
verdict on an abstraction. Plus one **conflict pair**, because a single
replaceable policy proves configurability and two prove composability. The pair
must pit two *resolutions* against each other: "never leave this context" versus
"spill to the adjacent output" resolves by filtering under the strengths above —
correct, and no evidence about precedence.

**Cost of being wrong:** medium to high, and mostly in the config API. Policies
are what users write; a vocabulary that cannot separate refusal from
inapplicability, or that makes every operation negotiate, is expensive to
retire. It touches no persistence unless policies are stored — which argues for
values now, storage later.

**Leaning (author, no authority):** the pipeline, with the strengths and the four
moments as its vocabulary; no algebra, no policy DSL, no generic evaluation
framework; fix the silent no-op first; close the tension only after the conflict
pair, and only if the grid is filled by mechanisms rather than by names.

### The audit (IDE-027, 2026-12-09)

Read against source at today's line numbers, and the move and split cases run
against the model (`rfc-004-audit-cases.lisp`, the first thing in this folder
that was executed). The tension stays open: this fills the grid and disputes
three of the claims above.

**The six cases.** "Scope" is who holds the decision today, not who should.

| # | Case | Stage that decides | Scope that holds it | Strength | Says why |
|---|---|---|---|---|---|
| 1 | move outside the root | admissibility, when the root rule's traits refuse the wrap; premise, for a lone window; else resolution picks the wrap | traits are declared by the layout and applied to the root by the model (`direction.lisp:264`); the choice of wrap is the `or` (`:285-297`), which no scope holds | constraint: root-only by DEC-222; no-axis and along-axis by DEC-175 | no: five reasons, one value |
| 2 | move into a full container | none: no premise exists to fail | nobody | nothing | n/a |
| 3 | move to a window in another cell | the directional verbs never leave their tree; in the by-context verbs, premise and admissibility both | context (`context.lisp:328-363`) | precondition (see below) | partly: two of four speak |
| 4 | focus at an edge | premise | none of the four: the plan's geometry (`neighbour.lisp:48-69`); no rule is asked | nothing to lift; "no wrap" is fixed | no, and one reason only |
| 5 | `group` with no neighbour | premise, borrowed from focus (`commands.lisp:498-502`) | as case 4 | nothing | no |
| 6 | `split` at a boundary | resolution, at arrival and not at the command | the operation: `insert-beside` (`tree.lisp:487-500`) | fixed | no, and it has three silent ends |

Case notes, each a finding rather than a gloss:

1. **Five reasons, two kinds.** The run returns the tree itself (`eq`) for: a
   window at the end of the root's axis moving along it; a lone window; a root
   with no axis (master-stack, a stack window moving outwards); a root-only root
   (run-h); an absent window. Two are premise (no subject, no other window) and
   three admissibility. ISS-029's count of two *kinds* holds.
2. **Fullness is a name.** Nothing under `src/model` has a capacity. A
   destination cannot decline an entrant: the `:entry` contract is "always a
   container position" (`direction.lisp:9`), and the source parent's `:step`
   names the sibling which `take-step` then enters (`:202-215`). Run: a window
   steps into a five-tab container without a question. So admission is decided by
   the container being left, never by the one being entered.
3. **The directional verbs stop at the tree.** `tree-move` takes one tree and
   `plan-neighbour` one plan. Crossing is `move-window` (by designator) and
   `move-to-next-context` (by place in the context sequence,
   `commands.lisp:735-738`), and there the answers differ again: the end of the
   sequence and the same context twice are silent; an unattachable window and a
   source that does not hold it call `refuse` (`context.lisp:232`, `:344`); a
   destination that already holds the window silently becomes a different
   outcome, detach only (`:346-347`).
4. **Focus asks no rule.** It is the one directional verb outside the
   question protocol, so "focus at an edge" cannot be answered by a layout
   today. The layer filter is the only constraint, and its lift is a separate
   verb (`focus-other-layer`).
5. **The constraint is checked after the premise.** `group` looks for a partner
   first, so the warning needs a neighbour to fire. It is a plain `warn`, not
   `refuse`, and `group-left` and its siblings pass a rule that is never
   root-only, so from a key it is unreachable.
6. **Split and move answer the same question differently.** Both ask `:beside`
   and both can be told nil. `move` then climbs and at last wraps the root;
   `split` groups the target where it stands and never climbs (run: `:top` of a
   window in a share-h gives `(share-h a (share-v new w))`). Two fixed
   resolutions of one premise failure, each owned by its operation. The intent
   lapses silently three ways: the anchor changed, the target left the tiles
   (`cell.lisp:231-236`), a later `split` replaced it. And it is fulfilled by any
   arrival through `entry-position` (`context.lisp:235-242`): an attach, an
   unfloat, a move from another context, not only "the next new window" the
   docstring names. Whether that is intended is DEC-025's to say; not checked.

**The grid.** A cell holds a mechanism or the word *name*.

| scope | premise | admissibility | resolution |
|---|---|---|---|
| layout | `:step`, `:beside` (rule or default) | `axis`, `root-only-p`, read by `wrap-root`; trusted | `:entry`; a `(:replace …)` step, as master-stack's hop |
| container | *name* (rule params such as `:left-max` are the layout's data) | *name* | *name* |
| context | the context sequence; which cell holds the window | attachable, held by the source | the new-window policy and the hint (`tree.lisp:421-433`) |
| session | *name* (no output adjacency) | *name* | `*entry-policy*`, an input the layout's entry reads; it chooses within one outcome, not among outcomes |
| **the operation** | `plan-neighbour` for focus and group | the layer filter; `group`'s root-only check | `tree-move`'s `or`; `insert-beside`'s fall to grouping; focus's "no wrap" |

Seven of twelve cells are occupied, and the fifth row is the finding. Every
resolution that chooses *among kinds of outcome* sits in a row the four-scope
vocabulary does not have. Context is occupied, but only for the by-context
verbs; no directional verb reaches it.

**Three disputes with the vocabulary above.**

1. **Four scopes are two, plus an owner nobody listed.** Layout and context
   hold mechanisms. Container holds none that is not the layout's. Session
   holds one knob. The operation holds the rest. "Origin, not authority" needs
   the operation as an origin or it describes a system that is not this one.
   **Adjudicated (user, 2026-12-09): accepted, as description only.** The
   operation is a fifth origin in this vocabulary. Whether a verb *should* hold
   these decisions is not decided: the user has no conviction that it should
   not, and wants the evidence tabled and the question examined before it is
   too late to ask.
2. **Three strengths do not cover the code, and one of them is nearly empty.**
   The tree already separates kinds by *channel*: `error` for a handler or
   caller bug (`direction.lisp:223-225`, `tree.lisp:567-571`); `refuse`, a typed
   `refusal` that the control path answers as `(:refused …)`
   (`control.lisp:9-15`, `:279-299`), for a request about the wrong subject;
   silence for no candidate. A refused *subject* is none of invariant,
   constraint or resolution. Call it a precondition. And "constraint, liftable
   by an explicit force" has one clear instance, root-only, whose lift is
   calling the model directly (DEC-222: "the model stays general"). Nothing in
   the tree is liftable on purpose.
   **Corrected (user, 2026-12-09):** the audit did not search the decision
   records. The no-axis and along-axis refusals are deliberate, by DEC-175: a
   wrap of a root with no axis answered every dead move, and two presses
   dissolved a master-stack root into a plain tiling (RV-060 F-14); a wrap could
   also destroy an opaque container through normalise (F-13). So "constraint"
   has three decided members, not one, and "nearly empty" is withdrawn. That
   none is liftable on purpose stands.
   **Adjudicated (user, 2026-12-09): strength is restated, not extended.** A
   stop names its stage and what it lacks. At the premise the lack is a valid
   subject; at admissibility, authority over a named constraint; at resolution,
   another outcome. Invariant is the one case that lacks nothing anybody can
   supply. So strength is not a separate axis from stage, and precondition is
   the premise-stage lack, not a fourth strength. The lack is not "more
   arguments": the caller may have to know the API well enough to take another
   route, which the user accepts as reasonable. No `force` is designed; DEC-175
   shows what an override that only permits would bring back. The `stop` value
   ISS-029 added already has this shape.
3. **The ceiling is `tree-move`'s return, not `edit-tree`.**
   `edit-through-seat-selection` already carries a second value past that
   boundary in a closure (the kept selection, `commands.lisp:299-308`). The
   boundary drops nothing an edit offers; no edit offers anything. This narrows
   T6's "one boundary for every operation" and makes ISS-029 smaller than it
   read.
   **Adjudicated (user, 2026-12-09): the narrowing is accepted as a statement
   about the code and the near-term cost of change, and about the path. It is
   not a ruling on the ideal.** ISS-029 then used the route: `tree-move`'s stop
   reaches `move` with no change to `edit-tree`. The route is per caller, and
   whether the boundary itself should carry an account is open; revisit when a
   second operation returns one.

**The conflict pair, on paper.** A share-h root `(a b w)`, `w` at the right end,
another cell on the output to the right; `move right`. Today nothing changes
(case 1). Two resolutions, both admissible, neither filtering the other: the
session's *spill* (`w` goes to the cell on the right) and the container's
*cycle* (`w` goes to the front).

- The cascade already has a precedence, and it is **nearest first**: the
  window's parent (`:step`), then each ancestor outwards (`:beside`), then the
  root (wrap). Put the pair in that order and cycle answers before spill is
  asked. No rule about scopes is needed, so this pair collapses too, by order
  where the first collapsed by filter.
- It becomes a contest only when the outer is meant to win over an inner that
  would answer: spill at this output's edge *although* master-stack would hop.
  Under nearest-first that needs the inner made to decline, which is a policy
  wrapped round a rule. That is T1, not T9.
- The other way out, one authored list at one place, cannot conflict because it
  has one author. It proves configurability, which was never in doubt.
- The invariant case exists in the tree. A cell holds a window once (ADR-005
  lets two cells hold it). Spill towards a cell that already holds `w` would,
  by today's mechanism, detach it from this one and add it nowhere
  (`context.lisp:346-347`): the window leaves the screen. So spill needs an
  admissibility check against another cell, which `tree-move`'s signature
  cannot make and whose result is not a tree.

What the pair teaches, as inference from the above rather than as a decision:
the cheap half of T9 is the **tail** of the cascade, what to do when every
container has declined, and that is one list with one author. Composition
between a rule's own answer and an outer preference is the same problem as T1's
layer, so "T9 is one function and one exported variable from being testable"
is true of the tail only. And an outcome that leaves the tree makes the
operation's result a decision value, not a tree with a reason beside it.

**Adjudicated (user, 2026-12-09).** The nearest-first reading is accepted as
fact about the code. The rest is accepted as a **hypothesis to test**, not as a
ruling on the ideal: T9 has a *tail* (what happens after every container has
declined; one list, one author; testable in a config today because `move`
returns its stop) and a *middle* (an outer preference against a rule that would
answer), which looks coupled to T1 and is undecided. Two alternatives were not
examined and stay open: an **outer-first** order, in which the session decides
and may delegate inwards; and a rule exposing its own decline as a per-container
param. The method, in the user's words: ideal interactivity is too hard to
reason about in a vacuum, being a gestalt of the whole thing, so the way to
learn is to make the behaviour changeable in the running WM and try it. The
tail is therefore prototyped in the user's config before anything is worked on
paper.

**The prototype (2026-12-09).** In the user's config: `*move-tail*`, a function
of the stop and the side, run by `move-then-tail` when `move` returns a stop;
the four move keys are bound to it. The first tail carries the window to the
next context on `:along-axis` moving right. Not yet tried in a running WM. It
reaches no internals, and it marks two gaps: no cell "on the output to the
right" exists, so the next context stands in for spill; and nothing exported
sends a window to the front of its row, so cycle cannot be tried yet.

**Tried live (user, 2026-12-09).** Three tails, in order. (1) Carry to the next
context on `:along-axis`: never fired, because the user's root is master-stack
and stops with `:no-axis`. (2) Carry on either: worked, and was rejected, since
a dedicated binding already does it. (3) On `:no-axis`, push the window out
beside the layout in a new root, `(share-h (master-stack m s1) s2)`: "an
improvement over the default behaviour". That third tail is an override of a
decided constraint (DEC-175), chosen by a config that read the stop: the first
instance of "authority over a named constraint" being supplied. Filed as
IMP-120, which records the conflict with DEC-175 and three internal reaches.
What the trial does not settle: how the second press feels (the master-stack
then dissolves, DEC-175's reason), and whether this belongs in the rule's
`:step`, in `tree-move`, or in the tail.
A second trial orbited one window round the master-stack and returned it,
with no collapse, and "felt like it doing what it should". Replayed against the
model, only the first press used the prototype: after it the root has an axis,
so the rest is the existing wrap. The dissolve needs other stack windows pushed
out, one press each, and the master-stack collapses only when its master is the
last in it. Detail in IMP-120.
The user's one complaint was the return: entering the master-stack from above
put the window last, where the master frame was expected. That is the rule's
own `:entry` answer, and a config replaced it by redeclaring the rule's traits:
the layout row's resolution cell is extensible in practice, as claimed, at the
cost of one internal reach and a slot-by-slot copy of the traits.
After more use the user reached odd states (a master-stack nested in a
master-stack) and still judged the wrap "better than just 'computer says no'":
what the states call for is seeing the structure (IDE-009) and unwrapping a
container (IMP-121). For this tension that is a data point about refusals in
general: a refusal that protects structure was valued less than an outcome
plus the means to inspect and undo it.

**What a report must carry (for ISS-029).** That nothing changed is already
visible: every no-op returns the tree itself. Why needs three things the run
found distinct: the stage that stopped it (no subject, no candidate, refused);
for a refusal, the constraint and the container that held it (always the root
today); and a channel. The typed `refusal` already exists and already reaches
the wire, so the open choice is which stops are refusals. An edge is not one.

## T10 — Should a container's children be the current extension of a relationship?

A container whose members are "windows of the orrery project, by recency"
rather than a stored child list.

| Option | What it buys | What it costs |
|---|---|---|
| **A. No — membership stays structural; a rule may reorder what it is given** | nothing new to persist, no trigger, operations unchanged | membership cannot be derived; the desktop remains a record of manual placement |
| **B. A node whose membership is derived, recomputed per sequence** | the desktop becomes a projection of relationships | membership *is* structure, so it inherits T1's costs; needs a trigger; needs write-through legality; feedback loops |
| **C. Read-only projection — derived, displayable, not editable** | B's value without the write-through question | two kinds of container, and the difference must be visible or it will be guessed wrong |

Evidence narrows the question. Ordering is **already** a rule's business: a
`:step` handler may answer `(:replace CHILDREN ENTRY)` (`direction.lisp`), so a
rule can reorder its children today. What no mechanism can do is change *which*
children, or be asked **when nothing happens** — after a manage sequence the cell
replans and arranges (`wm.lisp:324-330`), and nothing requests a sequence
otherwise (no clock, no subscription; weak evidence, a grep that found nothing).
So the residual question is **membership plus trigger**, not arrangement.

The unexamined half is the write. If a container is ordered by recency and a
window is dragged to the front, the operation means: change the history, override
the order, pin it, switch to manual, or refuse. Dragging a window out of a
doctrine-derived container means: change the graph, exclude it from this view, or
nothing. Deriving a view is easy; interpreting a write to it is a separate
policy, and it is what decides whether B is read-only, overridable or
authoritative.

**Settles it:** one worked derived container, read-only, ordered by a window
attribute, with no external integration — enough to price the trigger and prove
the operation interface survives it. It cannot settle before T1 (a derived node
is a node), and it must not inflate T9.

**Cost of being wrong:** high — schema, cardinality, feedback loops, and every
operation's assumption that displayed membership is membership.

**Leaning (author, no authority):** not before T1; C first; and adopt now the one
constraint that costs nothing — membership edits go through `replace-children`
and must not assume they may write.

## Reading order

All ten are coupled except T4, and the couplings decide the sitting:

- **T1 + T2, one sitting.** Layer-or-node decides whether instance addressing is
  a new problem (layer) or a free one (node). Answering either alone produces a
  design that contradicts the other.
- **T3 after T1.** A contract transformation is a property of a layer; where
  layers live changes what a layer may claim. T3's guarantee vocabulary is also
  where T9's strengths and T10's projection legality belong, so it is the
  cheapest of the three to settle first.
- **T5 + T6, one sitting; T5 closed 2026-12-09.** The failure record is a provenance record; choosing a
  recovery policy without a place to record it produces a silent one — which is
  ISS-029 in miniature, already in the tree.
- **T6 behind T9 where it stops being inspection.** T9's report slots are T6's
  provenance: distinguishing refusal from inapplicability is a reporting decision
  before it is an outcome decision, and the record T6 wants cannot be written by
  an operation whose return value is a tree and nothing else.
- **T10 after T1 and after T9's interface question.** A derived node is a node;
  and the operation interface must not assume displayed membership is writable
  before anything derives membership.
- **T4 independently; closed 2026-12-09.** It is about existing code, needs no new mechanism, and is
  the one tension a reviewer can settle by enumeration alone.
- **T7 closed 2026-12-09; T8 after IMP-105.**

Nothing here is a plan. Each tension closes when an argument on evidence kills
its alternatives; a tie is a signal to gather evidence, not to prefer the
familiar shape.
