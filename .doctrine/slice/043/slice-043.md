# Embeds: show another context's windows in this one, as a prototype

A prototype run (`PROTOTYPE.md`) for `IDE-024`. The design (`design.md`) and the plan
(`plan.md`) are written by hand: no design run, no phase sheets, no criteria ids.

**Outcome (2026-12-25): accepted by the user, promoted in place.** Audited on RV-308,
reconciled by REV-061. The questions below are answered: (1) one new lookup serves the
commands that act inside an embed (DEC-482); (2) yes, it stays; (3) a frame, and a bar
with the home's name (DEC-485). What was left out is IMP-241.

## User Impact

A stack of agent terminals lives in one context and shows inside several task contexts.
A terminal opened or closed in one place is opened or closed in all of them.

## Context

What an embed is, and what each command does in one, is ruled in `RFC-003` §2.7 and
`rfc-003-command-targets.md`. The first use, agent terminals, was named by the user on
2026-12-20. Three questions are open, and this run exists to answer them:

1. Does it take one new lookup, "which tree holds this item", as floating containers did,
   or do commands need to know about embeds one by one?
2. Is a live stack shared by several contexts useful in daily work?
3. What marks an embed's edges on screen?

## Scope & Objectives

Make an embed, draw it, focus and edit through it, open new windows in it, remove it, and
keep it across a restart.

Widened by the user, 2026-12-20, during the trial: drags and moves across an embed's edge,
which were a non-goal. In three steps, each tried before the next:

1. place, Alt-swap and resize within one embed;
2. drag a window out: attached in the host, kept by the home (`RFC-003` §2.7);
3. drag a window in: it enters the embed (§2.7). `move-*` steps past one, as before: the user,
   2026-12-20, once it was seen that a tile moved past an embed would stay in its home;
4. drag a window from one embed to another: it moves, and the first home gives it up.

## Non-Goals

- one target twice in one host (`RFC-004` T4)
- an embed inside an embed: the inner one is not shown
- an embed in a float, a pad or the pins
- an Alt-swap across an embed's edge, and `group-*` across it
- a container as an embed's target, rather than a whole context
- a scrolling strip inside an embed: it is laid out as `share-h`
