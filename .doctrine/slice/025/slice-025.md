# Commands resolve the cell that shows their window

## Context

From IMP-113, the first step in RFC-003's order of work (context, structure
and presentation). Scoped 2026-12-09; no design yet.

`current-cell` answers two questions at once. They have the same answer today,
because one context is shown at a time:

| meaning | examples |
|---|---|
| the cell the coming pass is for | `render`, hit testing, the selection outline |
| the cell that shows a given window | split, move, toggle floating, close |

A third meaning was assumed and is not one: the sequence — switch context,
where a new window lands — asks `current-context` and takes `context-cell`
where it needs a cell. A third *fact* does exist, the cell the last render
drew, but it already has its own name and reader (`wm-rendered-cell`), and
DEC-246 keeps it apart from both.

The two answers stop agreeing when a second context is on screen: a pad or
the pinned layer (IMP-114), or a context embedded in another's tree (IDE-024).
A focused pad window is then held by a cell other than the one whose tiles lie
under it.

This slice names the two apart while they still agree, so the later work
supplies one thing — what the resolver walks — instead of re-deciding, site by
site, which cell shows a window.

Evidence to design from:

- `rfc-003-identity-audit.md` §5: twenty rows of sites that infer a structure
  from "the current cell". Written against RFC-003's brief, so its "needs"
  column speaks of roots and mounts, which the Outcome dropped. Read the
  sites, not the remedies.
- RFC-003's Outcome, Decision 5 (proposed, to be confirmed site by site): a
  command on a window acts on the cell that holds it; a command about tiles
  acts on the current context; a new window with no rule lands in the current
  context.
- `current-cell` occurs 35 times across 6 files under `src/`: 21 in
  `src/commands/commands.lisp`, 5 in `src/wm/wm.lisp`, 3 in
  `src/wm/seat.lisp`, 2 in `src/wm/drag.lisp`, 3 in `src/packages.lisp`, 1 in
  `src/wm/context.lisp` (its definition). That is 31 uses once the definition,
  the two package exports and one docstring example are removed. Counted by the
  research round, 2026-12-10; the 2026-12-09 count of 32 lines was short. The
  design treats every count as a snapshot and rests nothing on it.
- `rfc-004.md`, § "Open: how this composes with RFC-003": what RFC-004 expects
  of this slice and what follows it.

## Scope & Objectives

1. **One resolver**: which cell holds this window, as shown. It returns the
   cell, not the tree, because commands also need the floating list, the
   insertion hint and the tree writer. Today it always answers the current
   cell.
2. **Every `current-cell` site classified**, and each meaning given its own
   name: `showing-cell (window)` and `presented-cell`, with `current-cell`
   retired (DEC-244). The sequence meaning takes no cell from `current-cell` at
   all — that code asks `current-context` — so it needs no new name. The
   classification is the slice's main artefact: a table, site by site, with the
   reason for each call and, for the sites that keep reading `presented-cell`,
   which question they are really asking. Six more sites read the presented
   cell by default rather than by name, through the default cell of
   `plan-inputs` or `fresh-plan`; they are recorded with the table, not
   changed. (Amended 2026-12-10: counted five at first, and said "without
   naming it"; `focused-neighbour` was added to the table under RV-115 F-7, and
   `arrange` names the cell for `replan` while taking the default for its
   inputs. The design's table is authoritative.)
3. **Decision 5 confirmed or corrected site by site.** Where a site does not
   fit one of the meanings, that is a finding for the user, not a judgement
   call. One site does not fit: `carry-item`, whose item, source context and
   focus can sit in different cells. The design reports it and records the
   table's answer; IMP-114 settles what the command should do.
4. **No behaviour change.** The existing tests are renamed with the symbol,
   not altered in behaviour (DEC-244). Two helpers take the cell as an
   argument, `focused-neighbour` and `float-focused-p`, so that a command
   resolves once; the guards the resolver's NIL answer needs are silent, as an
   edit naming an absent window is today (REQ-036). One refusal is new:
   `edit-float-box` on a window no presented cell holds writes nothing, where
   today it writes that window's box from the presented cell's area and style.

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
  every test. Settled (DEC-247): two-cell behaviour tests for the resolver, plus
  the census as a pre-closure check. The table is a record, not a review gate.
  Two guards are testable today, where a site takes a window that need not be
  in the presented cell — `click-focus`, whose refusal the suite already tests,
  and `edit-float-box`; the other nine of the eleven sites that ask the resolver
  ask about the focused window and cannot be distinguished. That residue
  surfaces when a second context is shown.
- **Where the resolver reads from.** Settled (DEC-245): the presented cells'
  membership, by `cell-holds-window-p`, answering NIL when none holds the
  window. Not the stored plan (DEC-032's staleness, and the plan records no
  cell), and not a search over cells (ADR-005).
- **Names.** Settled (DEC-244): `showing-cell (window)` and `presented-cell`;
  `current-cell` retired. PRD-002's glossary defines "candidate",
  "membership", "layer" and "root"; neither new name collides.
- **Assumption, dropped**: `current-cell` was assumed to survive as the
  sequence meaning. It does not survive at all. The user's config calls it
  once (`~/.config/orrery/init.lisp:29`) and is renamed with the rest.
- **Soft predecessor**: CHR-022 (shared headless test fixtures) has landed.
  Its `windows-by-name` (`t/fixtures/wm.lisp:325`) is what the two-cell tests
  stand on.
- No other agent edits `src/commands/commands.lisp` or `t/` at present (user,
  2026-12-10), and this work commits in the main tree. Keep its phases short
  anyway: it touches 21 sites in one file.

## Verification and closure intent

- No `current-cell` remains under `src/`, in `t/`, in `README.md`, in
  `SPEC-001` or in the user's config — every document the design's file table
  commits to — and every site that took one is in the classification table
  under `showing-cell` or `presented-cell`. The reads that take the presented
  cell by default are recorded beside it. That check is about the symbol; it
  says nothing about them.
- The suite passes with every existing test renamed and none altered in
  behaviour; new tests cover the resolver's two-cell cases and
  `edit-float-box`'s NIL refusal, and `click-focus`'s existing refusal test
  stays green unaltered.
- `nix develop -c just gate` and `nix develop -c just perturb` green
  (POL-001, POL-002).
- The table records Decision 5 as confirmed or as corrected, site by site,
  with any site that fits neither meaning raised as a finding for the user.

## Summary

## Follow-Ups

- IMP-058, directly after.
- Then IMP-093, IMP-122, IMP-114, IDE-024, in that order (`rfc-004.md`).
- CHR-032 — re-audit the classification once a second context is shown.
- CHR-033 — sweep the prose this slice leaves: "the current cell" in
  docstrings and comments, and the reclassified sites' docstrings.
