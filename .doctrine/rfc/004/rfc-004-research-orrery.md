<!--
Provenance: research artefact for RFC-004 (Evidence). Observations of orrery's
own source, established on 2026-12-09 by reading and grepping the working tree
(at the state of the RFC's authoring commit). Every claim carries a file:line.
Nothing was run: no test suite, no WM session. Where a claim rests on a
docstring's own words rather than behaviour observed at run time, the docstring
is named. Objective observations only: no recommendation lives in this file.
-->

# Orrery: the mechanisms RFC-004 leans on

Read against `/workspace/orrery/src` and `/workspace/orrery/t`. The XMonad side
of the comparison is in `rfc-004-research-xmonad-core.md` and
`rfc-004-research-xmonad-contrib.md`; the corpus survey is
`rfc-004-research-census.md`.

## 1. Tree, normalisation, and what a lineage node means

- **A container with one child and a transparent rule is collapsed.**
  `collapsible-p` is "one child and a transparent rule"
  (`src/model/tree.lisp:830-834`), and `normalise` "remove[s] empty containers"
  and "collapse[s] transparent one-child containers into their child, bottom
  up. The root is never removed or collapsed. Idempotent"
  (`src/model/tree.lisp:857-861`). Normalisation is applied by edit helpers,
  e.g. `without-items` normalises once after removing windows
  (`src/model/tree.lisp:539-542`).
- **`transparent-p` is defined by collapsing.** The trait's own docstring:
  "TRANSPARENT-P: a container of this rule with one child collapses into that
  child" (`src/model/rule.lisp:24-32`). There is no other meaning of the flag.
- **Grouping decisions consult the parent's position in the lineage.**
  `already-grouped-p` is true only when the rule is transparent *and* either
  the group is one member or the parent is a non-root container of that rule
  whose children are exactly the members in order
  (`src/model/tree.lisp:544-556`). A node inserted above a container changes
  this predicate's answer.
- **The lineage is the address space for selection and for direction.** See
  §5 and §6.

## 2. Rule identity: traits and params

- **Traits hang off the symbol.** `rule-traits` is `(get rule 'rule-traits)`
  with defaults when absent; its setter is `(setf (get rule 'rule-traits))`
  (`src/model/rule.lisp:43-48`). There is no other registry: a rule is
  identified by the symbol whose plist carries the traits.
- **The trait struct has nine slots**: `axis`, `transparent-p`, `root-only-p`,
  and the four direction handlers `move-edge`, `step`, `beside`, `entry`, plus
  `mirror` and `reserve` (`src/model/rule.lisp:20-41`). `reserve` is
  `(params rect style) -> (values reserve content)`.
- **The traits are trusted, not verified.** SPEC-002: "Rule authors are
  responsible for ensuring their declared traits agree with what the rule
  places" (`spec-002.md:322-324`, tech tier 002-arrangement-engine).
- **Params are per container, keyed by the rule's name.**
  `rule-params-key` is `(intern (symbol-name rule) :keyword)` ("the keyword
  under which a container keeps RULE's params entry", citing DEC-207;
  `src/model/tree.lisp:318-321`). The key is the symbol's **name only**.
- **The save format qualifies a rule by package; the params key does not.**
  `encode-rule` writes `(package-name symbol-name)` and reports a note when a
  symbol has no home package (`src/model/restart-state.lisp:606-610`).
  Consequence: two rules of the same name in different packages are distinct
  rules on the way to disk and share one params entry in a container's plist.
- **A rule need not exist to be installed.** `tree-set-rule` checks only
  `(check-type rule symbol)` and writes it onto the container
  (`src/model/tree.lisp:693-699`).
- **The rules named in the running system**: the cycle is
  `(master-stack share-h share-v overlay tabbed)` (`src/wm/cell.lisp:25-27`);
  other rule symbols are named directly in the tree or by commands.

## 3. Plan and evaluation

- **The plan's fields**: `windows` (tiles in tree order, then floats bottom to
  top), `containers` (one entry per container with children, tree pre-order),
  `tree`, `floating`, `style`, `area`, `history`, `zoom`, `camera`; all
  read-only, shared with the plan, not to be modified; `(make-plan)` is the
  empty plan, "current for no real layout" (`src/model/plan.lisp:30-53`).
- **A container entry carries the container itself, not a rule symbol**: slots
  `container`, `rect`, `reserve`, `content`, `visible-p`, `active` — where
  `active` is "the child the evaluator passed to its rule" and `visible-p` is
  "inherited from its parent's entry and its parent's rule"
  (`src/model/plan.lisp:108-120`). The rule is read off the container.
- **A bad placement set is a named condition.** `invalid-placements` carries
  `:rule` (`src/model/plan.lisp:163-168`) and is raised when the rule's answer
  cannot be used (`:313-320`) and when a reserve does not fit (`:326-331`).
- **Evaluation is on the publish path.** `evaluate-cell` is called from
  `replan` (`src/wm/cell.lisp:263-277`) and from `fresh-plan`
  (`src/wm/wm.lisp:556-561`); `arrange` replans and then sends arrangements
  (`src/wm/wm.lisp:563-575`). No command evaluates the tree as part of its
  edit.
- **A rule failure empties the cell's plan.** `replan` sets the stored plan to
  `(make-plan)` *before* evaluating, deliberately — "so a condition that
  escapes evaluation leaves it empty" — and `evaluate-cell` wraps evaluation in
  `handler-case`, warns, and answers `(make-plan)`
  (`src/wm/cell.lisp:263-266`, `:238-253`).
- **A failed evaluation also leaves the camera alone**: "a failed evaluation
  answers the empty plan, whose camera is nil, so the cell keeps the camera it
  had" (`src/wm/cell.lisp:263-277`).

## 4. Directional questions: three shapes already in the code

| question | how it is resolved | where |
|---|---|---|
| `:step` | asked of the window's immediate parent, with fallbacks | `src/model/direction.lisp:288` |
| `:entry` | asked of the container the item is entering, for a position | `enter-container`, `src/model/direction.lisp:188-193` |
| `:beside` | climbed: "the nearest ancestor whose beside handler has a place towards SIDE"; structural default when none answers | `climb-beside`, `src/model/direction.lisp:236-251`; `wrap-root`, `:253-269` |
| `:move-edge` | climbed, same protocol | `src/model/resize.lisp:134`; `src/model/drag.lisp:121` |

- **`climb-answer` returns its respondent.** "The first answer up LINEAGE,
  (X G . above) … Returns that answer and the tail (X G . above) where it
  came; nil when no container answers. Edge moves and directional moves climb
  by it" (`src/model/tree.lisp:226-238`).
- **All three climbing call sites capture the tail**: `resize.lisp:134` binds
  `(answer tail)`, `direction.lisp:240-243` binds both and destructures the
  tail, `drag.lisp:121` takes `(nth-value 1 …)`. Nothing stores or displays it.

## 5. Selection

- **A seat selection is `(window, levels, tree, history)`**, immutable, with
  slots read only in `selection.lisp` (DEC-064); `levels` is "how many levels
  above it, 0 being the window" (`src/model/selection.lisp:16-28`).
- **It applies only under the same window, tree and history, compared by
  `eq`.** Otherwise the level reads as 0 (`src/model/selection.lisp:30-38`).
  The tree it was made under is part of its identity.
- **Resolution is positional**: `selected-lineage` is `(nthcdr level …)` over
  the focus's lineage (`src/model/selection.lisp:40-53`).
- **There is a second, identity-based representation**: `selected-item` is "the
  outlined container, else FOCUS" (`src/model/selection.lisp:151-154`), and
  `selection-of` builds a seat selection from "ITEM, WINDOW or a container
  holding it" — nil when the item is not on the window's lineage
  (`src/model/selection.lisp:156-161`). So a container can be selected by
  identity, but only one on some window's lineage.

## 6. Failure handling on the publish path

- Rule evaluation failure: §3 above.
- `handler-case` in `evaluate-cell` answers `(make-plan)` for the whole cell
  (`src/wm/cell.lisp:238-253`). There is no per-container containment and no
  diagnostic in the plan.
- A client request the WM cannot honour does not fail the cell: it is proposed
  and the cell's plan records the output rect it asked for
  (`src/wm/cell.lisp:255-261`, slots `requested-p`, `output-rect`).

## 7. Tests and harness

- **Model property suite**: `t/properties.lisp`. `normalise` idempotence on
  random trees (`:572`), canonical form retained by edits (`:593`), windows
  conserved (`:600`), one plan entry per window (`:607`).
- **Reach properties written beside the property they protect**:
  `edge-move-generator-reaches-an-ancestor` (`:1410`),
  `move-generator-includes-steps-enters-and-climbs` (`:1451`),
  `group-and-hint-generators-reach-their-paths` (`:1808`), with
  `with-centred-reach` as the helper (`:47`).
- **River stand-ins with no compositor**: `t/fixtures/wm.lisp` provides
  `sized-output` (`:8`) and `sized-window` (`:24`), `river-manager` as a
  versioned global proxy stand-in (`:20-23`), `adopted-window` (`:30`) and
  `register-windows` (`:41`); "Hand-built WMs, seats and outputs; no
  compositor" (`:1`).
- **Headless suites drive the real `wm/` code**: `t/chrome-headless.lisp`,
  `t/control-headless.lisp`, `t/context-headless.lisp`, `t/drag-headless.lisp`,
  `t/layer-shell.lisp`, `t/headless.lisp`.

## 8. Governance already in force

- **Realised occurrence is `(cell . window)`**, and the audit that produced
  RFC-003 "identified two existing meanings of occurrence: a child in a
  structure, and the `(cell . window)` pair used by focus history and
  presentation consumers" — resolve this before introducing mounts
  (`rfc-003.md:65`, `:72`).
- **Mount rules**: a root mounts at most once per cell (`:77`); mounts
  reference roots, not other mounts (`:80`); "avoid separately minted
  occurrence and mount IDs" (`:84`).
- **Competing candidates for one window across mounted roots** are resolved by
  presentation elision, not structural mutation (`:118`).
- **Plan occurrences** are read with `plan-occurrence plan window` (`:138`).
- **STD-001**: tests supply the shipped config they read. **STD-002**: tests
  state behaviour, not shape. **POL-001**: orrery's own code compiles with zero
  warnings.

## 9. What this file does not establish

- No behaviour was observed at run time; every claim is source or docstring.
- The interaction between `normalise` and a *non-transparent* one-child
  container was not exercised; only the definitions were read.
- Whether any rule currently declares `transparent-p` was not enumerated.
- The plan's container entries were read from the struct definition and its
  docstring, not from a printed plan.
