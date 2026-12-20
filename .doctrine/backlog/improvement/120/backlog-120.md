# IMP-120: A move stopped by a no-axis root pushes the window out beside the layout

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Second trial (user, live, 2026-12-09)

The user pushed one window right of the master-stack, then moved it below,
left of, and above the layout, then down, which returned it. "At no point did
the MS layout collapse. It felt like it doing what it should."

Replayed against the model (not live), the same presses give:

    pushed right   (share-h (master-stack m s1 s2) w)
    down           (share-v (master-stack m s1 s2) w)
    left           (share-h w (master-stack m s1 s2))
    up             (share-v w (master-stack m s1 s2))
    down           (share-v (master-stack m s1 s2 w))

What this shows, and what it does not:

- Only the first press used the prototype. Once the root has an axis, the
  orbit is orrery's own wrap, and the return is an ordinary step into the
  master-stack.
- The root is left as a one-child share-v round the master-stack (IDE-010's
  wrapper root). From then on a move outwards wraps natively and the tail is
  not consulted. So the prototype changes the first press only.
- DEC-175's dissolve was not exercised: it needs *other* stack windows pushed
  the same way. In the model, each further press takes one more window out
  into the row, and the master-stack collapses only when its master is the
  last one in it: `(share-h m s1 s2 w)`. DEC-175's example had three windows,
  so it dissolved on the second press; with more, it takes one press per
  window.
- DEC-175's other reason, that the wrap answers every stray press against an
  edge, is a matter of living with it and is not yet tested.

## The return (user, 2026-12-09)

On the last press of the orbit the window re-entered the master-stack from
above and landed last, at the bottom of the stack. The user: "if anything
returning it vertically into the layout should have put it in the Master frame
not the bottom right".

That is master-stack's `:entry` handler (`master-stack-entry`,
`src/model/direction.lisp`): `:last` travelling `:top` or `:bottom`. A
prototype in the user's config replaces the rule's entry trait so that a
vertical arrival answers `:first`; sideways arrivals keep orrery's answer.
Against the model: from above or below, `(master-stack w m s1 s2)`. Not yet
tried live.

It needed one internal reach (`master-stack-entry`, to delegate the sideways
cases) and a slot-by-slot rebuild of the traits, because `rule-traits` has no
"these traits, with this slot replaced". Both are gaps.

## Lived with, briefly (user, 2026-12-09)

- The master entry "works good now", live.
- Dissolving the layout by moving everything out and cycling windows "can put
  it into 'interesting' states, like a MS with a nested MS".
- Verdict: "still an improvement", and "still better than just 'computer says
  no'". What it highlights is the need for better observability (IDE-009) and
  for unwrapping an outlined container (IMP-121), not a reason to refuse the
  wrap.

So DEC-175's dissolve concern is real and was reproduced, and the user's
present weighing is that reachable odd states plus the means to see and repair
them beat a refusal. This is evidence for revisiting DEC-175. It is not the
revision.

## Design (2026-12-20)

By sketch, no slice: the change is one condition in `wrap-constraint`
(`src/model/direction.lisp`) and one branch in `master-stack-entry`. It replaces the
config's `*move-tail*`, `move-then-tail` and `wrap-root-anyway`.

**Question 1, decided by the user: option A.** A move with no place wraps any root but
a root-only one (`run-h`), across its axis when it has one. This revises DEC-175, whose
record follows when it is built. Put to the user before the answer, from a simulation
against the model: a two-window master-stack dissolves in one press
(`(master-stack m s)`, s right, gives `(share-h m s)`), a three-window one in two.
Refused: B, wrap but not where the old root would collapse at once; C, keep DEC-175 and
ship the tail as a separate command or option.

**Question 2, decided by the user: yes.** A window entering a master-stack from above or
below becomes the master, as in the config's prototype. Left and right are unchanged.

**Built 2026-12-20** in `src/model/direction.lisp`. The stop `:no-axis` is gone: nothing
can return it. `move` still returns its stop, so a config can build a tail of its own;
orrery ships no hook for one. DEC-175, SPEC-002 and `docs/keys.md` follow.

Consequences, seen in the tests:

- A selected run pushed out keeps its container's rule, as a run leaving any container
  does, so two stack windows pushed out of a master-stack root make a second
  master-stack beside it. `select-parent` then `unwrap`, or another rule, undoes it.
- A lone open window beside a minimised one can be pushed out too, and the master-stack
  collapses round the bar. A row root already did this.
- SL-036's promise that a master-stack with nothing open does not change holds for its
  step, resize and mirror. The tests now ask the step handler, since `tree-move` can
  wrap there. No command reaches that case, as nothing has the focus.

**Promoted and retired 2026-12-20.** The config's four `move-then-tail` rows in
`bindings.lisp` and both prototypes in `extend.lisp` are gone (CHR-030). The config,
less its start and services, loads in a scratch image without them.
