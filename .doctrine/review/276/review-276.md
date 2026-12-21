# Review RV-276 — reconciliation of SL-045

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of SL-045, in the primary checkout. Surface: b461b252 to
125946d0, six phases (`ac9256db`, `c9aa2b1b`, `0a2735f2`, `fbb8150f`,
`1c10651e`, `125946d0`). No source file changed between 125946d0 and the audit.
Subject: `design.md` sec-1 to sec-7, DEC-393 to DEC-399, `plan.toml`.

Lines of attack:

- The move itself: attach before detach, history order read before either write,
  held windows opened, departures settled once per move and never after a refusal.
- `move-window-to-context` keeps its contract after handing over its float case.
- A refusal changes nothing: no pad or context made for a new name.
- Carry: the keyboard on the carried window, the right container outlined or none,
  one summon with a target.
- Newly ordinary state: a group in a pad or the pins, met by commands this slice
  did not change (`toggle-floating`, detach, attach, minimise, adoption, restore).
- Scope (`slice conformance`), the 100 commitments, POL-001, POL-002, STD-001 to
  STD-005.
- Governance the slice makes stale: SPEC-003, its requirements and four decisions.

## Synthesis

SL-045 delivers its design. One primitive, `move-float-to-context`, moves a whole
float between any two contexts, and every route that moves one ends there. The sends
float tiles first and then use it, so a pad or the pins can hold a group. No
behaviour contradicts the design or a commitment. Two docstrings were fixed (F-2);
no code changed.

**Evidence, run for this audit.** Unit 27,949 checks, 0 failed; lint 0 warnings;
Luau tests pass; `doctrine check gate` passes; integration 196 tests, 1,318 checks,
0 failed; `just perturb` `all: pass` (POL-002). `verify-vt`: all 22 criteria pass.
Unit, lint and Luau ran again after F-2; integration and perturb ran before it, and
F-2 changes docstrings only. Of the 100 commitments, 99 name plan criteria that
exist; C-100, the governance revision, is deferred to reconcile. The user accepted
the picker hand check as a whole, not row by row (`notes.md` § VH-1).

**Checked by reading.** The order inside the move, the single use of
`with-pad-departures` per move, every check before the first write, and the
one-window path against its old text. The phases' breakage controls, 100-odd in
all, were not run again.

**What the audit found.** Mostly text that has fallen behind: the selectors (F-1),
three details of the design (F-3), four decisions and SPEC-003 (F-4), and passages
and requirements the slice's own list of owed revisions had missed (F-5, F-9).

**One important behaviour.** A send checks the whole selection before it writes
(`check-sendable`, `src/commands/tiers.lisp`), so a refused send to a new name makes
no pad. `a-refused-send-to-pad-makes-no-pad` (`t/pads.lisp`) shows it.

**Standing risks and accepted tradeoffs.**

- `toggle-floating` on a group in an overlay tiles only the focused window and
  splits the group, silently (F-6, IMP-214). It follows DEC-278, written when
  overlays held only plain floats. `unpin`, then `toggle-floating`, is the way
  round. This is the gap a user is likeliest to meet.
- A new window opened from a group in an overlay tiles in the current context
  instead of joining the group (F-8, IMP-093).
- A tiled container moved onto windows the destination holds leaves them
  minimised, where a floating one opens them (ISS-061, known at design).
- A refusal through the picker shows only as a notification, which a shown pad can
  hide (IMP-213).
- PHASE-04/VT-1's last words describe a state that cannot occur (F-7, tolerated).

Sources worth opening before reconcile: `doctrine show DEC-351` (its consequence is
now false), `doctrine show DEC-394` (what may move whole), `doctrine show DEC-399`
(why a held window opens, which REQ-049 contradicts).

## Reconciliation Brief

### Per-slice (direct edit)

1. **Selectors** (F-1). `doctrine slice selector add` with intent `design-target`:
   `src/wm/departures.lisp`, `t/fixtures/wm.lisp`. `doctrine slice selector rm`:
   `t/context.lisp`. This is the change `slice conformance` reads. Mirror it in
   `design.md` § Code impact (source and test rows) and in § Test
   plan's heading "Moves, unpin and carry", which names `t/context.lisp`.
2. **`design.md` sec-5 and sec-3** (F-3).
   - § Moves between contexts: `move-floating-items` takes one window too and
     hands it to `move-window`.
   - Same section: `run-to-context` takes an optional check of the destination,
     run before `check-movable`; `carry-to-context` passes
     `check-carry-destination`.
   - § pin and unpin: `unpin` calls `move-floating-items` for every selection. It
     refuses a wider one unless the keyboard's context is the pins.
   - § The functions (sec-3): name `sendable-box`, the box of one window for
     `check-sendable`.
3. **`slice-045.md` § Follow-Ups** (F-8): IMP-093 keeps "a window opened with the
   keyboard on a group in a pad or a pin". Add IMP-214 (F-6).

### Governance/spec (one REV)

1. **DEC-351** (F-4): replace the consequence. A floating container moves whole, and
   a tiled run or container is sent as one float (DEC-393, DEC-394). The rejected
   alternative's reason ("cannot reach a pad or a pin") no longer holds. The choice
   stands: one window selected leaves its container.
2. **DEC-214** (F-4): "in the destination tree" becomes "in the destination, its
   tree or its float" (DEC-395).
3. **DEC-282** (F-4): `send-to-pad` "moves a window" becomes "moves the selection, as
   one float" (DEC-393). "Writes neither slot nor flag" stays.
4. **DEC-283** (F-4): a pad's live floats include windows inside open floating
   containers; the front float gives its first summonable window in tree order; an
   explicit target comes first (DEC-398).
5. **SPEC-003** (F-4, F-5):
   - (a) § Attach, detach and move: add `move-float-to-context` (whole, open,
     floating, in its box; outcome, then what arrived; partial overlap, DEC-394,
     DEC-399). `move-window-to-context` hands a plain float to it. Part of a floating
     container is refused unless the destination holds every window of it.
     `send-to-overlay` takes the selection, checks it whole and sends one float
     (DEC-393, DEC-397). A commanded move to a sequence context takes whole floats
     too; `carry-to-context` refuses a pad and the pins (DEC-395).
   - (b) The table under "Moving and showing are separate": `pin` moves by
     `send-to-overlay`, `unpin` by `move-floating-items`. `pin-window` is the
     exported move alone for one window only; adjust the sentence that says the
     first call is exported.
   - (c) § Focus across tiers, the departure rules, and the last paragraph of
     § Definitions and commands: moves run in `with-pad-departures`, not by hand.
   - (d) § Definitions and commands: five commands. `send-to-pad` takes the
     selection; add `carry-to-pad` (DEC-395).
   - (e) The evidence table: a row for whole-float moves, `t/floating-containers.lisp`.
   - (f) § Focus across tiers, Summon, and § Primitives: grouped windows and the
     optional target (DEC-398).
   - (g) § Focus across tiers, Focusing a window: a window in a group in the hidden
     pins is found too; `raise-or-run` told to show pads summons once, with the
     window as target.
   - (h) § Decisions: add DEC-351 and DEC-393 to DEC-399.
6. **REQ-049 and REQ-051** (F-9). REQ-049: a `:detached` move opens the destination's
   occurrence and keeps its other marks; a floating container moves whole with its
   box. `move-items-to-context` still keeps the minimised marks (ISS-061). REQ-051:
   an explicit target the pad floats open comes first; the front float may be a
   group's first open window.

## Reconciliation Outcome

The user agreed to the whole set on 2026-12-21 ("yes"), with the edits summarised
in front of them and the passages in full in REV-050.

### Direct edits applied

- Selectors (F-1): `src/wm/departures.lisp` and `t/fixtures/wm.lisp` added,
  `t/context.lisp` removed. `slice conformance 45`: 19 conformant, none undeclared
  or undelivered. Mirrored in `design.md` sec-6 and sec-7.
- `design.md` sec-3 and sec-5 (F-3): `sendable-box`, `move-floating-items` with one
  window, the destination check of `run-to-context`, and `unpin`.
- `slice-045.md` § Follow-Ups (F-6, F-8): what IMP-093 keeps, and IMP-214.

### REVs completed

- REV-050 (`reconcile-sl-045`): done. SPEC-003, REQ-049 and REQ-051 (F-4, F-5, F-9).
  DEC-351, DEC-214, DEC-282 and DEC-283 (F-4) were edited in the same pass: a change
  row cannot name a decision.

### Fixed, tolerated or followed up

- F-2: fixed during the audit (035eaaf6).
- F-6: follow-up, IMP-214. F-8: follow-up, IMP-093.
- F-7: tolerated; rationale in the finding's disposition.
