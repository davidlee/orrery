# Commands resolve the cell that shows their window

## Context

From IMP-113, the first step in RFC-003's order of work (context, structure
and presentation). Scoped 2026-12-09; no design yet.

`current-cell` answers three questions at once. They have the same answer
today, because one context is shown at a time:

| meaning | examples |
|---|---|
| what is shown | `render`, hit testing, the selection outline |
| what a command acts on | split, move, toggle floating, close |
| the sequence | switch context, where a new window lands |

They stop having the same answer when a second context is on screen: a pad or
the pinned layer (IMP-114), or a context embedded in another's tree (IDE-024).
A focused pad window is then held by a cell other than the one whose tiles lie
under it.

This slice separates the three meanings while they still agree, so the later
work changes one answer and not thirty call sites.

Evidence to design from:

- `rfc-003-identity-audit.md` §5: twenty rows of sites that infer a structure
  from "the current cell". Written against RFC-003's brief, so its "needs"
  column speaks of roots and mounts, which the Outcome dropped. Read the
  sites, not the remedies.
- RFC-003's Outcome, Decision 5 (proposed, to be confirmed site by site): a
  command on a window acts on the cell that holds it; a command about tiles
  acts on the current context; a new window with no rule lands in the current
  context.
- `current-cell` occurs on 32 lines under `src/`: 21 in
  `src/commands/commands.lisp`, 6 in `src/wm/wm.lisp`, 2 each in
  `src/wm/seat.lisp` and `src/wm/drag.lisp`, 1 in `src/wm/context.lisp` (its
  definition). Counted 2026-12-09; IMP-113 says 35.
- `rfc-004.md`, § "Open: how this composes with RFC-003": what RFC-004 expects
  of this slice and what follows it.

## Scope & Objectives

1. **One resolver**: which cell holds this window, as shown. It returns the
   cell, not the tree, because commands also need the floating list, the
   insertion hint and the tree writer. Today it always answers the current
   cell.
2. **Every `current-cell` site classified** as shown, acted-on or sequence,
   and each meaning given its own name. The classification is the slice's
   main artefact: a table, site by site, with the reason for each call.
3. **Decision 5 confirmed or corrected site by site.** Where a site does not
   fit one of the three meanings, that is a finding for the user, not a
   judgement call.
4. **No behaviour change.** The existing tests hold unchanged.

## Non-Goals

- A second shown context of any kind. No pad, no pinned layer, no embedded
  context (IMP-114, IDE-024).
- The selection naming its container by id (IMP-058). It runs directly after
  this slice. This slice must not make it harder: do not add new `eq`-tree
  keys.
- Floating containers (IMP-093).
- A stop from `move-to-context` (IMP-122), or any change to what an operation
  reports (RFC-004 T9).
- Several outputs (IMP-004). The resolver's shape should not rule out a plan
  that records its output, but nothing here adds it.
- The membership conflations of the audit's rows 10 to 14
  (`context-blank-p`, `window-contexts` and others), unless a site cannot be
  classified without touching one. Then stop and ask.
- Revising any accepted record. RFC-003's Outcome revises none.

## Risks, assumptions, open questions

- **The classification cannot be tested by behaviour.** With one shown
  context every answer is the same cell, so a site classified wrongly passes
  every test. Design must say how a wrong classification would be caught: a
  test double with two cells, a review of the table by the user, or both.
- **Where the resolver reads from.** IMP-113's sketch says the plan that
  shows the window, because a window can be in several contexts and a search
  of contexts is ambiguous. A plan does not record its cell today (IMP-004
  notes it carries no output), and DEC-032 has plan-reading commands evaluate
  a plan on demand while the stored plan is for render. Which plan, and what
  it must carry, is the first design question.
- **Names.** Three names for three meanings is the proposal. PRD-002's
  glossary already defines "candidate", "membership", "layer" and "root";
  the new names must not collide.
- **Assumption**: `current-cell` keeps existing as the sequence meaning, or
  under a new name; nothing outside `src/` and `t/` calls it. The user's
  config may. Check before renaming an exported symbol.
- **Soft predecessor**: CHR-022 (shared headless test fixtures) is recorded
  `after` on IMP-113. Open; decide at design whether it must land first.
- Other sessions edit `src/commands/commands.lisp` often. This slice touches
  21 sites there; keep its phases short.

## Verification and closure intent

- Every `current-cell` site under `src/` is in the classification table and
  uses the name for its meaning. A grep shows no unclassified site.
- The suite passes with no existing test changed; new tests only for the
  resolver and for whatever guards the classification.
- `nix develop -c just gate` and `nix develop -c just perturb` green
  (POL-001, POL-002).
- The user has read the classification table and agreed Decision 5 as
  confirmed or as corrected.

## Summary

## Follow-Ups

- IMP-058, directly after.
- Then IMP-093, IMP-122, IMP-114, IDE-024, in that order (`rfc-004.md`).
