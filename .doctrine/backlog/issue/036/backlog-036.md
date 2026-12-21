# ISS-036: Accordion movement: a step onto a container child takes its slot, not its inside

Raised by the user, 2026-12-11, in the config-prototype session that also produced
IMP-135 (directional focus onto a container strip). The same symptom, one input
path over: in a concertina, moving the focused window towards a neighbouring
child that *is* a container drops the window inside it instead of taking the
slot.

## Reproduction

Checked headless through `tree-move` (`move-outcome` in `t/direction.lisp`),
nothing reproduced in a running session.

```
(accordion () a (tabbed () b c) d)      move a :bottom
  now   (accordion () (tabbed () b a c) d)   a became a tab; the slot did not move
(accordion () (share-v () a b) c)       move c :top
  now   (accordion () (share-v () a b c))    c swallowed into the column
```

The other direction already behaves:

```
(accordion () (share-v () a b) c)       move b :bottom
  ->    (accordion () a b c)                 column's step exhausted, b climbs beside it
```

So leaving a slot works and taking one does not. That asymmetry is the
complaint.

## Cause (checked)

`take-step` (`src/model/direction.lisp:202`) decides by what the sibling holds: a
container is entered, whatever the step answer said. `accordion` has no `:step`
handler, so its answer is plain adjacency — `default-step`
(`direction.lisp:43`) next to the neighbour — and a container child on that side
is entered.

## Decision (user)

**An accordion's children are its slots, and taking a slot is a swap, container
or window.** The accordion's axis is the whole meaning of its child
order, so a step along it is never a dive. A dive is what a perpendicular step
into a column means — `(share-h …)` moving right into a `share-v` — and that
stays as it is.

## Constraint (user, this session)

**No non-accordion movement may change.** Within a `tabbed` container, for
instance, a step keeps doing exactly what it does now.

That rules out the first sketch's shared change: honouring `:swap` inside
`take-step` would also alter `master-stack`'s step where a column holds a
container, and it would falsify the banner contract at `direction.lisp:4` ("no
handler tests whether a sibling is a container").

## Taken: accordion only (**reverted — not in the main line**)

One handler, no shared machinery touched. `accordion-step`
(`src/model/direction.lisp`, beside `master-stack-step`) answers
`(:replace CHILDREN ENTRY)`, the container-level vocabulary for reordering its
own children, with `swap-members` and its own params passed through unchanged;
nil across the axis and at an end. `accordion` gains `:step 'accordion-step`
(`builtin-rules.lisp`).

It is also the right level: the decision belongs to the container, not to the
sibling — the handler behaves identically whether the neighbour holds a window
or a container, so the banner contract survives untouched.

Not touched: `take-step`, `master-stack`, `tabbed`, focus (IMP-135 is that
half), weights (the accordion derives heights from strips), layout (the rules
read the same child order), and `tabbed`'s non-axis step, which walks tab order
in every direction by design.

## Verification

- 4 rows in `*worked-moves*` (`t/direction.lisp`): both reproductions, the slot
  taking the weight of the item it trades with, and the leaving case beside
  them. One test names the contrast: outside the accordion a step onto a
  container still enters it.
- A prototype run over 13 non-accordion moves of every rule (overlay entry,
  column entry, tabbed order, master-stack swap and step, nested containers):
  **0 changed**, before and after the trait. The 16 pre-existing worked cases:
  **0 differ**.
- `just test`: 12728 checks green. `just lint`: 0 warnings.
- Still to do by eye in a live session: a concertina holding a tab group and a
  column, moving the focused window through both, then a nested accordion.

## Outstanding

SPEC-002 § Directional movement states "a step to a container enters it". The
accordion is now the one rule that takes the slot instead. That sentence needs a
one-line companion naming the accordion's exception (a REV through `/spec-tech`);
the general paragraph stays as it is.

## Reverted (2026-12-11)

The user instructed that this be taken out of the main line. `main` and
`stable` are back at `558f0e63` (the commit that filed this item). The
implementation survives only as unbookmarked commit `34ade35e`, and the
sections below read as a proposal and its design notes, not as shipped
behaviour. It was also aimed at the wrong path — see the correction below.
Do not re-land it without an approved sketch, and not before the user's
ruling on whether move-through-a-concertina should behave this way at all.

## Corrected: the press is focus, not move (2026-12-11)

Live session evidence, after the change was promoted and restarted.

- The press the user calls movement is `Super+Down`, which is `focus-down`
  (`*root-keymap*`, `src/commands/commands.lisp:1021`). Moving a window is
  `Super+Shift+Down` (`move-down`, line 1025); the config rebinds the shift
  arrows to `move-then-tail` (`~/.config/orrery/init.lisp:437-441`).
- So the reported symptom is in the focus path (`focus` → `focused-neighbour` →
  `plan-neighbour`, plan geometry), and it is **IMP-135**, already ruled and
  unimplemented. This item's headless reproductions exercise `tree-move`, a
  command the user does not press. Wrong half.
- The change itself was sound as built (image verified with
  `(rule-handler 'orrery.model::accordion :step)` → `ACCORDION-STEP`, a fresh
  tree swaps, and in the user's own pasted layout `jrqpzn5 :bottom` traded
  slots with the `share-v` below it) — but it was live for the wrong press, and
  is now out of the main line.

### Process

`34ade35e` was committed ahead of the user's approval of the revised sketch —
the user called it out, then instructed it be removed from the main line.
`main` and `stable` are back at `558f0e63`; the user must `just promote` and
restart to run the reverted code. The commit itself sits unbookmarked until the
user decides whether to abandon it. The SPEC-002 § Directional movement
companion sentence was never drafted and is not owed while this is out.

### Caveat for whoever probes next

Rule symbols are package-sensitive. Build a probe tree with
`orrery.model::accordion`, never `'accordion` read in `CL-USER`:
`CL-USER::ACCORDION` has no traits, so it dives and looks like a regression.
This mistake produced a wrong diagnosis in this session before it was caught.

## Note (2026-12-21, SL-044 reconcile, RV-269 F-2)

Superseded for `tabbed` by DEC-392: tabbed no longer walks tab order on every
side. It steps along its tab bar (left and right) and leaves the tabs up and
down. The constraint "No non-accordion movement may change" no longer covers
tabbed, and neither do this item's statements that tabbed's non-axis step walks
tab order. Accordion slot-taking itself is ISS-060's question.

## Resolved (2026-12-22, SL-046 reconcile, REV-051)

A move passes a container in every rule, not only in an accordion (DEC-400), which
replaces the constraint that no other rule's movement may change. Entering is
what join does. The focus half of the report is IMP-135.
