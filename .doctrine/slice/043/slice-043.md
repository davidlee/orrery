# Embeds: show another context's windows in this one, as a prototype

A prototype run (`PROTOTYPE.md`) for `IDE-024`. The design (`design.md`) and the plan
(`plan.md`) are written by hand: no design run, no phase sheets, no criteria ids.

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

## Non-Goals

- one target twice in one host (`RFC-004` T4)
- an embed inside an embed: the inner one is not shown
- an embed in a float, a pad or the pins
- drags that start in an embed or end in one, and `group-*` across its edge
- a scrolling strip inside an embed: it is laid out as `share-h`
