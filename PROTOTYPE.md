# Prototyping

For a change whose real risk is "does it read on screen?" or "is this the right
shape?", a slice is poor value: drafting, design review, planning and plan
review cost several sessions, all spent before anyone has looked at the thing.

A **prototype run** is the middle path. Code goes into a jj workspace, against
the real model, with real tests and the real gate — but the governance shrinks
to a design note and a step list that live in a slice folder. It ends in
*evidence*, not in a landed feature. Whether the code is kept is a later
decision, taken against review.

Three rungs, cheapest first. Take the lowest one that can answer the question:

| rung | where | cost | use for |
|---|---|---|---|
| **config** | `~/.config/orrery/init.lisp`, hot-loaded (PRD-003) | none: no tests, no governance | anything expressible in a rule, a command or a binding |
| **prototype run** | this document | a design note, a step list, tests, the gate | the change must reach `src/model` or the protocol |
| **slice** | `/slice` → `/design` → `/plan` → `/execute` | full ceremony | what survives, and anything with a spec boundary |

**Entry.** A run is always in service of a card: a backlog item that asks the
question. `doctrine slice new` records the run, the card records why. With no
card, the question is usually small enough for the config.

## The shape

1. **Research before sketching.** Read the code you will lean on — river's
   Zig, the protocol XML — rather than trusting memory, and cite `file:line` in
   the design. What you find here reshapes the sketch before it costs
   anything: in SL-022 a decoration surface's clipping changed the request the
   whole plan was built on.

2. **Sketch in the slice folder.** `doctrine slice new` for the id, then write
   `design.md` and `plan.md` by hand: the decision, the shape, the alternatives
   that lost; numbered steps, each saying what it must show when it is done.
   Skip `doctrine design` and `slice plan` — the CLI lifecycle is the thing
   being economised. Set the slice `started` and move it by hand.

3. **Agree before building.** Present the sketch and the plan; the user says go
   or reshapes it. Small tasks are sketch → agree → implement (AGENTS.md).

4. **TDD-lite, never TDD-optional.** Write just enough tests to steer the
   change, and keep them: they are the promotion asset, and they are what makes
   "keep this code" a decision rather than a hope. Prove behaviour, not shape
   (STD-002).

5. **Keep the gate green.** `just gate` and `just perturb` (POL-001, POL-002).
   A prototype skips ceremony, not the bar: a red tree is not evidence.

6. **Look at it.** Hot-load and iterate with the user in the loop — the
   screenshot is the verdict, and it will find what the tests cannot. The clip
   landed with the content trimmed and the chrome gone, which no unit test was
   ever going to say.

7. **Take notes as you go.** `notes.md` in the slice folder: what landed, what
   the code corrected, what reading the source changed, what the prototype
   cannot do yet. Context pages out mid-run; the notes are what a fresh agent
   and the harvest read.

8. **Harvest before you stop.** `/harvest` into the durable sinks — a `##
   Harvest` manifest, a DEC for each choice, a QUE for each unprobed question,
   memories for the traps, and the prototype's outcome written onto the backlog
   items it served. The code may be thrown away; the evidence must not be.

## What makes it work

- **Corrections go where they falsified something, immediately.** A design note
  found wrong is fixed in place, with the reason and the cost. A memory that
  turned out false is edited, not quietly bypassed.
- **Rough edges are named, not hidden.** "Deliberate rather than missed" is a
  section in the notes, so review argues about choices instead of guessing at
  omissions.
- **Reaching past an extension point is allowed, and marks a gap.** Internals
  are fine in a prototype; each one recorded (DEC-223) is a candidate item.
- **The notes end with a reviewer's brief.** Where the blast radius is, and
  what the deliberate edges are.
- **One track.** Doubts and gap-findings go on the card that owns the work;
  minting a backlog item per thought forks the track and loses the thread.
- **Commits are separable.** Code and `.doctrine` in separate commits, each
  saying what changed and why: the reviewer reads the code and the design on
  different passes, and a run that mixes them cannot be unpicked later.

## Ending a run

The user decides, against the review, between two exits:

- **promote in place** — patch the prototype where it stands, and let the
  burden fall on tests and review rather than on a re-plan;
- **re-slice** — a slice with the prototype as its evidence, designed properly
  now that the question it existed to answer has an answer.

Either way the prototype's `notes.md`, its DECs and its backlog updates are
what the next unit inherits. Write them for someone who was not there.

The worked example is SL-022 (`.doctrine/slice/022/`): a design that fitted in
two pages, a plan of six steps, four new tests and three renames, three commits
of code and three of doctrine, one corrected design, two memories rewritten,
two written, one decision, one open question, and both backlog items it served
left better off than they were found.
