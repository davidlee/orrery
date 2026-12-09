# An operation that does nothing reports nothing

Found while examining RFC-004 T9 (operation policy). Four operations answer
"what if the premise fails" four different ways, and only one of them says so:

| operation | when the premise fails | feedback |
|---|---|---|
| `move` | `wrap-root`, else return `TREE` (`direction.lisp:271-300`) | none |
| `focus` | nothing; geometric, same layer only (`neighbour.lisp:48-55`) | none |
| `split` | stores an intent, fulfilled at manage time (`commands.lisp:524-531`, `cell.lisp:222-235`, used at `context.lisp:242`) | none, and none when the intent lapses |
| `group` | refuses a root-only rule (`commands.lisp:533-546`) | warns (`commands.lisp:49-51`) |

The narrow defect: `tree-move` returns `TREE` unchanged for **two different
reasons** — no candidate at any ancestor, and a structural outcome refused by the
root rule's traits (`axis` forbids the wrap, or the rule is `root-only`) — so a
caller cannot tell a container with no room from a container that forbids the
move. `group` shows the in-tree precedent for saying so loudly.

Consequences beyond the user seeing nothing happen:

- no policy could prefer one outcome over the other, because neither is a value;
- `climb-answer` already returns its respondent (`tree.lisp:226-238`) and every
  caller keeps the tail, so the information exists one frame down and is
  discarded at the boundary;
- T6's provenance record has no slot to fill.

**Not in scope.** Deciding *which* outcome a failed premise should have. That is
RFC-004 T9's audit. This item is about reporting, which is separable from it —
the vocabulary a report uses is T9's, but "say that nothing changed" does not
wait for it.

**Acceptance sketch.** For each of the cases above: the operation reports whether
it changed the model, and when it did not, distinguishes *no candidate* from
*refused*. Tests assert over the report, not over a warning string. Windows are
not spammed: a report is a value the caller may render, not a log line per
keypress.

**Options for the shape**, none settled: warn like `group`;
return a reason from the tree edit; or adopt the pipeline stages from T9 so a
report names the stage that stopped it.

## Sketch, after the audit (2026-12-09) — superseded by "Agreed shape" below

The audit (RFC-004 §T9, IDE-027) changes three things above:

- "Say that nothing changed" is free today: every no-op returns the tree itself
  (`eq`), verified by run. Only *why* needs work.
- The boundary is not the obstacle. `edit-through-seat-selection` already
  carries a second value past `edit-tree` in a closure (`commands.lisp:289-308`).
- A typed report channel exists: `refuse` signals a `refusal`, which the
  control path answers as `(:refused …)` (`control.lisp:9-15`, `:279-299`).
  `group`'s warning is a plain `warn` and misses it.

Proposed shape, smallest first:

1. `tree-move` returns `(values tree stop)`. `stop` is nil when the tree
   changed, else one of `(:no-subject)`, `(:no-candidate)`,
   `(:refused CONSTRAINT ROOT-RULE)` with `CONSTRAINT` one of `:along-axis`,
   `:no-axis`, `:root-only`. `wrap-root` is what knows, so it returns the
   constraint in place of nil. No caller that ignores the second value changes.
2. `move` reads `stop`: a `:refused` becomes `refuse` with a sentence naming the
   rule and the constraint; `:no-candidate` and `:no-subject` stay silent. An
   edge is not a refusal, and a key held down must not log.
3. `root-only-refused-p` calls `refuse`, so `group` and `set-rule` answer
   `:refused` over the socket like every other refusal.
4. Tests assert over `stop`, pure, in the model suite; one test per reason the
   run found.

Left out on purpose, each its own decision: `focus` and `group` with no
neighbour (one reason each, so silence is unambiguous); the hint that lapses
(three silent ends, and whether a lapse should speak is a product question);
the by-context verbs' silent ends (same context, end of the sequence, detach
only).

Open for the user: whether `:along-axis` and `:no-axis` are refusals worth a
sentence, or only `:root-only`. The first two fire at an ordinary screen edge
in ordinary layouts.

## Agreed shape (user, 2026-12-09)

The user's steer: `:along-axis` and `:no-axis` need no sentence (they fire at
an ordinary edge, and a sentence only shows at the REPL). What matters is that
the reason is **returned as data**, so that something can intercept it, for
example a policy that makes `:along-axis` in a given context trigger another
action.

1. `tree-move` returns `(values tree stop)`. `stop` is nil when an outcome was
   taken, else plain data: `(:no-subject)`, `(:no-candidate)`, or
   `(:inadmissible CONSTRAINT ROOT-RULE)` with `CONSTRAINT` one of
   `:along-axis`, `:no-axis`, `:root-only`. The kind is named for the stage,
   and not `:refused`, which is the control reply's word.
2. Premise before admissibility: a window with no other window beside it is
   `(:no-candidate)` whatever the root's rule.
3. `move` returns `stop`. That is the interception point, and it adds no hook:
   a config wraps `move` and reads its value. Only `:root-only` is also a
   `refuse` sentence.
4. `root-only-refused-p` calls `refuse`, so `group` and `set-rule` answer
   `:refused` on the socket.
5. No policy variable, no handler registry. Where the cascade's tail lives is
   T9's question and stays open.


## Done (2026-12-09)

- `wrap-constraint` (pure, `src/model/direction.lisp`) names the constraint;
  `wrap-root` and `tree-move` both read it. `tree-move` returns
  `(values tree stop)`.
- `edit-through-seat-selection` returns a third value of its edit, beside the
  kept selection; `edit-selected-item` passes the edit's second value up;
  `move` returns the stop and refuses only `:root-only`.
- `root-only-refused-p` refuses, through the shared `refuse-root-only`.
- Order when several constraints hold: `:no-axis`, `:along-axis`, `:root-only`.
- A container item that holds every window is `(:no-candidate)` too. The first
  implementation crashed there under a root that admits the wrap; a test pins it.
- The stop does not cross the control socket: a command's value is answered as
  `{"ok": null}`. It is visible to an in-process caller, which is the
  interception point agreed. Putting it on the wire is a separate decision.
- Evidence: `just gate` 9630 checks pass, lint 0 warnings; `just perturb` all
  pass (both suites, every default perturbed).

Not done, as scoped out above: `focus` and `group` with no neighbour, the
lapsing hint, the by-context verbs' silent ends.
