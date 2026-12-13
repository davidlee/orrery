# Notes SL-031: A seat selection names its window or container by id, and keeps today's lifetime

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design triage (2026-12-13, exploring)

Superseded 2026-12-13 by the resolved inquiry (DEC-274 to DEC-277 and the
Harvest below). Kept as the record of what was asked; its open questions are
all answered.

Sources: `research/research.md` (round 1 and the identity audit); a full read
of `src/model/selection.lisp`.

### The central observation

While the `eq` tree guard passes, the tree is the same value, so a level and
an id name the same item. The two representations differ only at the edit
transitions: the four re-finders and `selection-in-tree`. That is where this
slice's work is, together with the comparison taxonomy.

### Open questions (become inquiries)

1. Representation: what the stored selection holds in place of LEVELS. Window
   at level 0, a container id above. One `item` slot, or a window slot plus an
   optional container id?
2. Fresh containers: group and wrap make a container with no id. The ids are
   minted only when the cell stores the tree (`edited-tree`,
   `src/wm/cell.lisp:122`), and stamping copies the containers on the path to
   the root. So a pure edit cannot name its new container by id. The position
   on the focus's lineage (the level) survives stamping, because stamping keeps
   the tree's shape. Is the level the transport across the stamp, converted to
   an id in `selection-in-tree`? Or does the pure layer return something else?
3. Resolver: the selected item is always on the focus's lineage. Is resolution
   "the container on the focus's lineage with this id", with no
   `find-container`?
4. Re-finding after an edit: one rule in place of four. Candidate: find the
   kept item in the new tree by identity, and if it has gone, take what
   replaced it. DEC-073 (collapse) lands on the replacement below;
   `selection-after-unwrap` lands on the nearest surviving ancestor above.
   Is that one rule or two? `arrived-selection` keeps its window-set search
   (DEC-214) and ends in the same constructor.
5. Comparison taxonomy: the identity predicate's name, home and nil-id rule.
   How `selection-of` splits (locate within one tree, find across versions).
   How version checks (`eq`) and within-tree locating (`eq`) are made
   explicit. User's question: is "locate a subtree within a larger tree" a
   named operation, or explicit at a few call sites? Count the 16 L sites by
   shape before answering.
6. Tests: the id-survival property over move, group, wrap and unwrap; the
   wrong-tree lookup; the two tests that read the representation
   (`t/selection.lisp:20-23`, `t/span.lisp:154`); a test where an edit
   rebuilds an item the old code found by `eq`.
7. Governance: what this revises (DEC-064, DEC-073's mechanism, DEC-214's
   "not by id", SPEC-002 § container edits through a selection), and which new
   decision records the representation.

### Risks

- Structural sharing is relied on implicitly (`kept-run`, `unwrap-containers`).
  Moving to identity removes the reliance, but a test must show the difference.
- SL-029 is in flight in `src/wm/` and `src/commands/`. Re-check before
  `/plan`.

### Assumptions

- Ids are unique across cells (DEC-085's single minter). Unverified.
- `stamp-ids` keeps shape: it adds ids and nothing else (✓ `tree.lisp:353`).

### Constraining governance

DEC-064 (private representation, one resolver), DEC-069 and DEC-083 (guards,
unchanged), DEC-073 (collapse lands on the replacement), DEC-176 (after a
movement verb, the same item), DEC-251 (extent stays), DEC-090 (ids by
`equal`), DEC-087 (id mechanics), DEC-245 (no cross-cell search), DEC-261
(the selection's cell), ADR-003 (pure L1), STD-002 and STD-003.

## Review passes (2026-12-13, reviewing)

RV-136, two passes, both relayed by the user. Pass 1 (Codex, over the
draft): F-1 to F-5, integrated before the sections were declared. Pass 2 (a
fresh hostile agent over the whole design, SBCL probes): verified F-1 to F-3
and F-5; contested F-4 and raised F-6 to F-8. All four answered `fix-now` at
design revision 39. F-4 and F-6 were one class (a fresh container found
through an old member object), fixed by `innermost-holder`.

Pass 2 replay (rev 39): F-8 verified; F-4, F-6, F-7 contested again (an
empty run member defeats a window-based lookup; the oracle missed the root
exception and assumed normal input). Answered at rev 43: `tree-group` names
its new container by a token id and returns it, `innermost-holder`
withdrawn; the property normalises its inputs and exempts the root.

Pass 3 replay (rev 43): F-6 verified. F-4 and F-7 contested again; the
reviewer's turns on RV-136 hold the cases. In short: a run moved out of its
container is kept by `settle-run` (`src/model/direction.lisp:331`) as
`container-with-rule`, which keeps the gather's token id, and the cell
stamps only nil ids, so the token reaches the stored tree; and pre-normalised
property inputs make the "unwrap parent replaced" branch unreachable, while a
root wrap can reparent and collapse the former root, so the root exception
holds only while that container is still the root. Answered at rev 46:
`release-run` renames the token to nil after UNGROUP (`tree-rename`, shared
with `tree-group`), so the cell mints the kept container's id; the user chose
to keep pre-normalised property inputs, with the unreachable branches (unwrap
parent replaced, outline lost on a move) in named non-normal tests and the
root exception limited to the current root. All findings verified; on the
user's instruction the five majors were reopened, given route `review`, and
re-verified (route only), and the pass re-concluded. Disposition conducted;
design accepted and locked at rev 49; slice moved to `plan`.

### Implementation passes (charter A)

- PHASE-01: pi `implement` red (13 tests, $0.05; one unused binding fixed by hand; two tests vacuous, found later), pi `implement` green (clean; reported 4 extra eql sites), pi `judgement` oracle (all PASS but EX-2/VT-1: flagged the vacuous stamped-rebuild test), pi `judgement` review → RV-148 (F-1..F-6), pi `implement` repair (F-1, F-2, F-4..F-6). Negative control `same-item-p` equal→eq: `same-item-p-follows-the-design-table` fails, restored byte for byte (cmp). Gotcha: removing one of two children from a transparent `share-v` collapses it under normalise — a "rebuilt container" fixture needs three children.
- PHASE-02: Sonnet capsule-worker red (EX-12 a–d, EX-13, EX-14; 10 red). VA-4 evidence: the ISS-037 command test red because the share-v (id 2) is outlined again after the no-op unwrap; EX-14 red because KEPT is a non-nil selection (window w, level 0, the new tree); the unfitting stale-rebind test red by arity, and today's 2-argument `selection-in-tree` probed on its fixture: `same-object=NIL new-object-against-stored=T level-vs-stored=3 lineage-len=3` (a rebind storing a level that does not fit). pi `implement` T2+T3 (one try; first fixture draft errored on root items, fixed in-run). Gate 14586. Probe with a strict `selection-at`: two existing tests build unrepresentable selections (RV-149 F-2/F-3). Negative control (`selection-in-tree` rebinding any selection whose tree is not STORED): 5 failures across the ISS-037, stale and unfitting tests; restored byte for byte (cmp). pi `judgement` oracle 26/26 PASS (one wrong note: an assertion message it read as inverted); pi `judgement` review → RV-149 (F-1..F-5); F-5 repaired by hand. Gate 14587/14587, lint 0.
- EX-6 range argument (PHASE-02/EX-6 asks it recorded): `selection-after-edit` stores `nth` of max(0, L + k − s) on the new lineage, L ≤ |old|−1, s = |old|−|new|, k = 1 only from `selection-after-unwrap`'s fallback, where the unwrapped container lies on the focus's lineage (s ≥ 1); so the index ≤ |new|−1 whenever FOCUS is in NEW-TREE, and the result is nil when it is not. `selection-after-unwrap`'s `level` is a position in `(rest path)`, so `(nth level path)` is on the path; `(1- (length path))` is the root.

### Implementation passes (charter B)

- PHASE-03: EN-2 list fixed by a probe before any source edit (the design's code redefined in-image over the PHASE-02 source; 6 pure tests in `t/selection.lisp` failed, all keeping a container selection across an edit that rebuilds every container above it; moved by hand to `stamped`, one also to `container-with-rule`; green on the old source and under the probe). pi `implement` red (10 tests, $0.12): 5 red (`stamped-ancestor-collapse-…` level 0 not 1; two direct `item-after-edit` tests, undefined function; `kept-run-stays-a-run-when-its-stamped-middle-is-rebuilt` run of 1 not 3; `unwrap-containers-unwraps-a-stamped-later-member-…` stop `:absent`). Green by construction against PHASE-02 (VA-2; each checked by the oracle against the removed code): the DEC-073 test (level 1 − 1 = 0 = w), `kept-run-across-a-container-with-rule-change-on-its-holder` (members `eq`), `kept-run-that-loses-a-member-…` (anchor fallback), `unwrap-selection-rolls-back-…` (`tree-unwrap` on the stale object gives `:absent`), `unwrap-selection-from-a-window-anchor-…` (id search), `resize-selection-at-a-run-edge-…` (1 − 1 = 0 = b). pi `implement` green (transcription, $0.02, clean). pi `judgement` oracle 22/22 PASS ($0.05). pi `judgement` review (ran out at 51 requests; one-turn continuation answered) → RV-150 F-1..F-9, from mutation probes: two tests passed on a nil kept selection and the membership check and the identity step were untested. pi `implement` repair (stopped at its ceiling with every edit landed; mutation checks rerun by me: each repaired test fails under its mutant). Negative control (`item-after-edit` without the identity step): 5 tests red, restored byte for byte (cmp). A power cut killed the first repair run before it edited; the tree was confirmed identical to the pre-repair diff and re-gated.

### Implementation passes (charter C)

- Checkpoint: RV-148 F-3 and RV-149 F-2/F-3 repaired per the user rulings; RV-151 F-2..F-6, F-9 repaired by hand (683cbb6f). Mutant evidence (`.doctrine/state/slice/031/mutants/`, runner `rt.sh`): shrink test red under `shrunk-selection` = identity; DEC-073 test red under `edit-through-selection` returning a nil selection; stale-move test red under `tree-move` = identity; run-direction test red under `selection-of` without the subtraction; `selection-at` signals on both old fixtures. Gate 14659/14659.
- PHASE-04: Sonnet capsule-worker red (7 tests + EX-8's assertion). VA-2 red, run by me against PHASE-03's code: `moving-a-run-whose-anchor-normalisation-dissolves-drops-the-outline` and `moving-a-run-whose-anchor-is-rebuilt-keeps-the-anchor-selected` signal `TYPE-ERROR (CONTAINER, NIL)` in `tree-gather`'s refit (RV-141 F-2); `grouping-a-run-whose-member-is-rebuilt-outlines-the-new-group` red with kept nil (3 checks). Green guards before the change: `moving-a-run-with-an-empty-member-keeps-the-anchor-selected` (the move keeps `tabbed`'s id), `grouping-a-run-with-an-empty-member-outlines-the-new-group-not-the-anchor` (the outline is the new group, not `tabbed`, which holds the same windows), `a-one-tile-grow-right-…-drops-the-outline` (EX-5, today's behaviour), `a-run-kept-under-another-rule-carries-no-token-in-its-tree` and the EX-8 assertion (token leak guards). pi `implement` green (hit its 60-request ceiling with every edit landed; diff checked by me, $0.07). Gate 14696. EX-6b's result form read off a probe and asserted. pi `judgement` oracle all PASS ($0.04; three wrong-reason notes), pi `judgement` review (ceiling at 51; one-turn continuation answered; $0.07) → RV-152 F-1..F-5: F-1, F-4, F-5 fixed, F-2 aligned (guards by plan), F-3 tolerated (unreachable by design); concluded. Mutant: `release-run` without the params restore fails the two master-stack run tests. Negative control (`release-run` without the `tree-rename` to nil, in-image): `a-run-kept-under-another-rule-carries-no-token-in-its-tree` and `move-up-on-a-run-keeps-it-side-by-side-and-selected` red; source untouched. Gate 14698/14698, lint 0.

### Implementation passes (charter D)

- Verify: one pi `judgement` verifier ($0.03) over all eleven RV-148/RV-149 findings against the current tree (named tests run, RV-149 F-2 under its shrink mutant): all hold; verified as raiser and both ledgers concluded.
- PHASE-05: pi `implement` T1-T3 from `runs/p05-spec.md` (ceiling at 60 with every edit landed; one-turn continuation answered; $0.12): unwrap in `random-edit`, EX-8, the property and its oracle; green on first run (one draw-destructuring slip). Sonnet capsule-worker: EX-4 witnesses, EX-6 named tests, VA-1 mutants (`mutants/p05-*`, record `runs/p05-controls.txt`). Opus capsule-worker review of the oracle with nine mutants: VA-2 holds; F-1 (move oracle abstained on every non-root ancestor; a non-root rekey-to-nil mutant passed) and F-2 (`:anchor-replaced` once in 4800 draws) major. pi `judgement` review ($0.01): F-8..F-11 on the EX-6 tests and unwrap draws. RV-153: pi `implement` repair (ceiling at 60, all edits landed, continuation answered; $0.08): survival bound for move ancestors (3319 asserted, 234 abstained over 1796 move draws), a third root generator with lone opaque containers, counts ≥ 10 each, run moves expect the run, first failure reported outside `for-all`. By hand: a test helper named `already-grouped-p` (the model's own name) renamed `grouping-changes-nothing-p`; branch counts as a plist; failure messages describe items. Branch counts on the fixed seed: anchor-kept 900, anchor-replaced 32, unwrap-parent-kept 354, root-wrap-collapse 57, group 261, retained-run-move 52 (run-kept 280). Red: the property is green on PHASE-04's code by construction; its red evidence is the negative controls. VA-1: with the token check off, `p05-va1-rekey-holder` and `p05-va1-rekey-root` (`container-with-rule` rekeys a rule change) turn the property red with `(:kept-item …) (:survivor-lost 1)` and no `:token`; the EX-4 witnesses give exactly `((:survivor-lost 2))` and `((:survivor-lost 1))`; unmutated green. EX-6: both named tests red under `p05-ex6-root-fallback` (`item-after-edit` falls to the root). pi `judgement` oracle ($0.04) all PASS (VA-3 by host gate). Gate 14730/14730, lint 0; unit 6.1 s over its 5 s budget (5.8 s before; RV-153 F-5 tolerated).

### Implementation passes (charter E)

- PHASE-06: no planned source change. EN-1: SL-029's close `7d8c62af` and
  the base `875c885a` are ancestors of the stack. pi `judgement` oracle
  ($0.03, 26 requests): EN-2, EX-2, EX-5, EX-7 all PASS; one note (below).
  My spot-check of EX-5: every sequence call in `selection.lisp`/`tree.lisp`
  over objects carries `:test`/`:key` (multi-line forms read by hand); the
  bare ones are type specifiers, keyword `member`s and `(remove nil …)`. pi
  `judgement` review → RV-154 F-1..F-4 (all minor): F-2 fixed (a36b7022),
  F-1 tolerated, F-3/F-4 aligned (user-ruled RV-149 repairs); a fresh pi
  verifier accepted all four; concluded. Host gates, fresh `nix develop`:
  before the repair gate 14730/14730, integration 1112/1112 (86.8 s, over its
  75 s budget; exit 0), perturb all pass; after it gate 14726/14726 (four
  tautological checks removed), lint 0, perturb all pass. `verify-vt` all
  PASS (PHASE-01..06).
- **EN-2 dispositions, re-recorded 2026-12-14 on the stack over SL-029
  `7d8c62af`** (first record: `plan.md` § Notes, against `caa2fae8`):
  - (a) unchanged. `edit-through-seat-selection`
    (`src/commands/commands.lisp`) resolves `focused-cell`, the keyboard's
    cell (`keyboard-focus`, else the presented cell): DEC-261's resolved
    focus. `call-with-selection` (`src/wm/seat.lisp`) is given that cell and
    reads its tree, the seat's focus in it and the stored history.
  - (b) unchanged. The call site passes `new-tree` (the edit's tree) and the
    tree `edit-tree` stored (`stamp-ids` of it) to `selection-in-tree`; that
    is its only production caller (`src/commands/commands.lisp:388`).
  - (c) unchanged in substance. `tier-chrome` (`src/wm/wm.lisp`) gives the
    outline only to the tiles tier of the keyboard's cell, through
    `outlined-items`: that tier's plan tree (`eq` to the cell tree; plan
    derivations copy `:tree`), the keyboard window, the seat's stored
    history. The selection's stored tree is read only as version checks
    (`selection-applies-p`, `selection-in-tree`). New since plan time
    (SL-029 `6616bd11`): `drawn-tiers` (`src/model/display.lisp`) withholds
    all chrome from tiers above a fullscreen one; it reads no tree and does
    not touch the selection. The docstring says a selection applies only
    under the focus it was made in (DEC-083). `switch-occurrences`' move to
    `src/wm/seat.lisp` compares occurrences, not selections.
  - (d) unchanged.
    `a-run-selected-in-the-base-is-void-and-unoutlined-once-a-pin-has-the-keyboard`
    (`t/tiers.lisp`).
- EX-7 boundary: source files changed are exactly design § Code impact's
  (`commands.lisp`, `selection.lisp`, `tree.lisp`, `packages.lisp`). Outside
  L1 two hunks change, not one: `edit-through-seat-selection` and the
  user-allowed `(values (tree-group …))` at `group-<side>` (RV-148 F-3,
  ruling 2026-12-13). The guards and resolver readers are unchanged but for
  explicit `:test`s; no reader of the struct's slots outside
  `selection.lisp`; the six other callers of `edit-through-seat-selection`
  are untouched and gain ISS-037's fix (a stale kept selection stays void).
- Audit hand-off: `orchestration.md` § Run log § Audit hand-off lists every
  existing test rewritten, by phase, and the refactors deferred to the audit.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-14 · slice: phases 6/6 completed, audit not begun · design: locked (rev 49) · stack over SL-029 close `7d8c62af` and main `875c885a` · RV-148..RV-154 all concluded (RV-151 F-3 repaired in `e9b64add`, Codex-verified) · next: land on main (linear), then /audit

### Produced

- Decisions: DEC-274 (comparisons by question, including exact shared objects),
  DEC-275 (anchor item), DEC-276 (stamping pair), DEC-277 (two re-find rules).
- ISS-037 (no-op edit revives a void selection), with DEC-276 as the design remedy.
- SL-031 design, 7 sections, locked at rev 49 (all sections user-reviewed); selectors.
- RV-136 F-1–F-8: three review passes and the responses. DEC-274 note
  (same object is the same item).
- DEC-248 note pointing at DEC-261; DEC-159 superseded by DEC-176.
- IMP-058 notes: the selection's cell (DEC-261), the representation (DEC-275).
- Plan: `plan.toml` (6 phases), `plan.md`, `commitment-ledger.toml` (154 rows,
  44 proofs, 2 variances); RV-140 and RV-141 (plan reviews, 9 findings, all
  verified); `orchestration.md` (super-orchestrator sketch); `t/span-commands.lisp`
  design-target selector.

### Learned

Held here because `research/` and the run snapshot (`.doctrine/state/`) are
gitignored.

**Identity audit, load-bearing sites** (from `research/research.md`; line
numbers as of 00dcb041, before SL-029 lands):

- Cross-version sites (an item from an older tree used in a newer one; work
  today only through structural sharing): `kept-run`
  `src/model/selection.lisp:221-233` (anchor via `selection-of` at `:228`; run
  compared by default `eql` `set-exclusive-or` at `:231`); `edit-run` `:296`;
  `release-run` `:267-269` (hand-written id compare, nil ids compare equal);
  `unwrap-containers` `:334-341`; `selection-after-unwrap` `:318-332`.
- Version checks (`eq` on whole values, keep): `selection-applies-p` `:46-47`,
  `edit-run` `:290`, `selection-in-tree` `:308`, `group-selection` `:402`,
  `resize-selection` `src/model/resize.lisp:171`.
- Default-`eql` sequence calls on objects needing an explicit test:
  `selection.lisp:231, 324, 368, 384`; `tree.lisp:157, 223, 469, 472, 611,
  966`.
- `(position item items :test #'eq)` over `sibling-items`: `selection.lisp:144,
  176, 191, 366` (no helper, per DEC-274).
- Code to remove: `selection-after-edit` `:207`, `selection-shortening` `:201`,
  the id code in `selection-after-unwrap`; `moved-selection` `:80` and
  `extended-selection` `:170` construct from a level and must take the item.
- Selection sites outside L1: `src/wm/seat.lisp:54-91` (`call-with-selection`),
  `src/commands/commands.lisp` `:232` (`close-window`), `:271`
  (`change-selection`), `:301` (`focus-sibling`), `:312-327`
  (`edit-through-seat-selection`, the one stamp crossing), `:853`
  (`select-arrived`); `src/wm/context.lisp:316`; `src/wm/wm.lisp:633`
  (`outlined-items`); `src/model/resize.lisp:166-173`;
  `src/model/direction.lisp:343-348`.
- Verified facts: `stamp-ids` adds ids and nothing else (`tree.lisp:353`); every
  cell gets the WM's minter (`src/wm/context.lisp:165`), so ids are unique
  across cells; `lineage` (`tree.lisp:194`) walks by `eq` and accepts any item.

**Test plan (inq-6, user "yes" 2026-12-13, Codex revisions adopted).**
Superseded by `design.md` § Verification, which absorbed it and the RV-136
repairs; where they differ, the design governs. Kept for its history only:

- Unit: `same-item-p` table (windows `eq`, containers by id, nil ids never
  equal, window never equals container); `item-in-tree` (exact object; rebuilt
  container by id via the `stamped` fixture `t/tree-literal.lisp:56`;
  unstamped rebuilt container misses; tree stamped by another minter misses,
  both trees stamped by ONE shared counting minter, since two fresh ones both
  start at 1, `t/fixtures/ids.lisp:5`); stamping pair (a real stamp of a fresh
  group keeps the selection on the new container; a stale selection comes back
  unchanged and void); ancestor-collapse regression asserted by the
  descendant's id; `kept-run` three-item run with a rebuilt middle (same id)
  stays a run.
- Command: ISS-037 regression (unrelated edit voids, no-op `unwrap` leaves it
  void). Unchanged contract tests: DEC-073 collapse, DEC-176 move drop
  (`t/commands.lisp:1092`), unwrap parent (`t/commands.lisp:875`).
- Properties (`t/properties.lisp`): add unwrap to `random-edit` (`:200`);
  count successful unwraps, root wraps via `:move`
  (`src/model/direction.lisp:294`) and groups (`:split` stays filtered by
  `tree-edit-p` `:1999`); selection-contract property by edit kind: container
  edits from the old anchor, unwrap from the old parent (parent selected even
  when the run started at a surviving window), a lost move checked through
  `outlined-container` = nil (`selected-item` falls back to the focus).
  Expected results independent of the re-finder: keep the exact-id witnesses
  (`t/tree.lisp:1535`); a successful unwrap asserts the surviving parent's id.
- Fixtures: identity-preserving rule changes use `container-with-rule`
  (`tree.lisp:799`); `with-rule-of` (`t/selection.lisp:43`) builds a fresh
  container and drops the id. `selection-at` (`t/selection.lisp:20-23`) builds
  via `selection-of`; `t/span.lisp:154` asks the resolver.

**Governance owed at reconcile (inq-7, user "yes" 2026-12-13; refined with
Codex's points, relayed by the user the same day):**

- DEC-064 note: DEC-275 replaces the representation; the private,
  one-resolver rule stands.
- DEC-073 note: DEC-277 replaces the mechanism; landing on the replacement
  stands.
- DEC-176 note: its "level policy for container edits" consequence is replaced
  by DEC-277; movement's same-item rule stands.
- RSK-011 note and the SPEC-002 REV (§ container edits through a selection):
  keep two things apart: re-finding an item after an edit (DEC-277), and
  carrying an already-kept item across the exact stamping pair (DEC-276).
- CPT-005 edit, and PRD-002's glossary (`selection`, `seat selection`,
  `selection's window`, lines ~151-153): define the generic selection by its
  kind; distinguish the seat selection's anchor item (DEC-275) from the focused
  window its validity guard checks. DEC-079 (the source of the old wording)
  gets a pointer to the revised definition.
- Pre-existing drift: DEC-164 (root wrap) says "DEC-159's level rule holds";
  DEC-159 is superseded by DEC-176. A note pointing to DEC-176, keeping the wrap
  behaviour.
- Not revised: DEC-214, DEC-069's A→B→A note.

**Working convention this session:** Codex sat in as a reviewer; the user
relayed its replies. Its points were checked against the code before adoption,
and the user's own assent was recorded for each act, never Codex's.

### Open

- SL-029 re-check, split by the user's ruling of 2026-12-13 (replies "yes, go
  ahead" and "and yes"): plan against SL-029's committed tip and build
  PHASE-01 to PHASE-05 before SL-029 lands. The fork and the PHASE-04 hand-back
  were checked at plan time (`plan.md` § Sequencing). The landed-code check is
  PHASE-06/EN-1 and EN-2.
- RV-141 F-1, option A (user, 2026-12-13): the stamping pair lands in PHASE-02,
  adding one argument at the call site in `src/commands/commands.lisp` while
  SL-029 is still changing that file. Resolve any conflict at the rebase.
- Count the pure tests that keep a container selection across an edit (they
  move to the `stamped` fixture). Done in PHASE-03: six, listed in its sheet
  and § Implementation passes (charter B).
- Codex checkpoint after charter B (PHASE-03): the run waits for the user's
  Codex review and sends an urgent notification when it is due (user,
  2026-12-13: "yeah wait on my codex review"; "send an urgent notification
  when it's time"). `orchestration.md` § Checkpoint.
- IMP-058 status `started`; IDE-028 (lifetime) and IMP-093 (forest) follow.

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-13. Operating sketch:
`orchestration.md`. Workspace `.worktrees/sl-031` (jj workspace `sl-031`);
every doctrine verb `-p .`.

- **Host gate** (authoritative): `nix develop -c just gate` from the workspace
  root. Baseline on base merge (SL-029 `ed372442` + main `2bc2b573`): unit
  14494/14494, lint 0. `nix develop -c just integration` 1112/1112;
  `nix develop -c just perturb` all pass.
- **pi forms** (probed with cwd = workspace): `read` and `implement` both have
  just, sbcl, shellcheck, jj, git (guarded), rg, orrery-run, foot, river; no
  nix; network on. `read` is read-only, `implement` writes the tree. In the
  `implement` form `just test` gives 14494/14494 and `just lint` 0 warnings:
  no sandbox-only failures. The jail keeps its own `~/.cache/common-lisp`;
  still, do not overlap a host gate and a pi compile.
- **Env**: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` unset (spawns run in the
  background; the parent is woken by a notification);
  `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset (capsule-workers allowed).
  Session in auto mode.
- **Other writers**: SL-029 audit/reconcile in `.worktrees/sl-029` (no new
  commits past `ed372442` at start). Main checkout may be edited by the user.
  Commit by explicit path only.
- **Operator inputs**: none needed.
- **Standing rulings**: `handover.md` § Standing user rulings (stamping pair
  in PHASE-02; Codex checkpoint after charter B, urgent notification, wait).

## Autonomy log

One line per envelope decision: phase · what · why · tier
(decided / deferred / escalated).

- PHASE-01 · added `:test #'eq` at four further default-`eql` sites in `tree.lisp` beyond EX-6's list (`place-child` position, `move-child` remove, `tree-update-child` substitute, `floating-input-entry` assoc) · VA-1 asks that every such call over tree objects or windows state its test; behaviour-preserving · decided
- PHASE-01 · `group-children` gained `&key id` to thread `tree-group`'s token · the design's sketch makes the group with `:id token`; callers unchanged · decided
- PHASE-01 · RV-148 F-3: `tree-group`'s second value now reaches `edit-run`'s STOP through `commands.lisp:679`, so `group-<side>` returns the group container instead of nil (latent: the control surface answers null for commands). The fix, `(values (tree-group …))`, is a second edit in `commands.lisp`, an interrupt under the envelope · not edited · escalated (user ruling needed)
- PHASE-02 · Sonnet capsule-worker wrote the EX-12–EX-14 red tests · orchestration.md § Model use names them (exact trees, exact outcomes) · decided
- PHASE-02 · `selection-at` fixture falls back to END = ITEM when the item has no sibling list (root) · needed to build root selections through `selection-of` (EX-8) · decided
- PHASE-02 · RV-149 F-2/F-3: the item representation cannot hold two existing fixtures' selections (`shrinking-a-run-keeps-its-anchor-and-level`: extent 1 with no sibling; `resolver-for-a-focus-not-in-the-tree-is-nil`: a window not in the tree), so both tests now pass partly vacuously. Repair edits two tests outside EX-8's list, an interrupt · not edited · escalated (user ruling needed)
- PHASE-02 · RV-149 F-1, F-4 tolerated (invariant-backed; VA-4 names the unfitting test) · decided
- seat · between A and B: rebased the base merge onto SL-029 `6f18fa6b` (its RV-147 audit, doctrine only); no conflicts; gate 14587/14587, lint 0; PHASE-01/02 deltas re-recorded · SL-029 activity, standing ruling · decided
- seat · `record-delta`/`verify-vt` from the workspace read and write `boundaries.toml` in the main checkout's ignored state (`/home/david/dev/orrery/.doctrine/state/slice/031/`); harmless, re-record after each rebase · tool behaviour · decided
- PHASE-03 · EN-2's list found by an in-image probe of the design's code over the PHASE-02 source, before any source edit · EN-2 asks the list before code; a probe is exact where reading is not · decided
- PHASE-03 · D1: the DEC-073 collapse test (`t/selection.lisp:293`) moves to `stamped`, assertions unchanged, although EX-10 says it passes unchanged · under the design's rule its unstamped root is rebuilt and missed (design § Behaviour that changes); no command-level DEC-073 test exists; the design outranks the plan · decided (flag for audit)
- PHASE-03 · RV-150 F-9 (inline child-rebuild in a test) tolerated; forward note for PHASE-04/05: make it a fixture if it recurs · decided
- user · RV-148 F-3: "allow the one line fix" (2026-12-13) — `(values (tree-group …))` at the `group-<side>` call in `src/commands/commands.lisp`, a second permitted edit there; charter C's first commit · ruling
- user · RV-149 F-2/F-3: "don't mind when the repairs are made as long as during the slice" (2026-12-13) — the proposed repair (`selection-at` asserts its inputs; the shrink test's anchor gets a sibling; the duplicate clause dropped or rebuilt) is authorised, any time before close; seat schedules it with RV-148 F-3 in charter C · ruling
- seat · between B and checkpoint: rebased the base merge onto SL-029 `531a3a9f` (RV-147 fixes `6616bd11`: `drawn-tiers` replaces `tier-chrome`'s fullscreen flag; `switch-occurrences` moves to `src/wm/seat.lisp`); no conflicts; gate 14653/14653, lint 0; PHASE-01..03 deltas re-recorded; new base merge `875c885af0eb`. PHASE-06/EN-2 must re-read the `tier-chrome` disposition · SL-029 activity, standing ruling · decided
- seat · checkpoint (user handed back Codex's pass 2026-12-14): Codex could not open a ledger (its sandbox's `.git` is read-only) and did not run its pi threads. Seat opened RV-151 (raiser `checkpoint`), recorded Codex's one finding (F-1, D1), ran the three pi threads itself and recorded F-2..F-9 unverified. Charter C adjudicates · checkpoint · decided
- seat · pi jail: `jj` in the jail cannot read this workspace (its `.jj/repo` points at the main repo, which is not mounted; the preflight probe saw only `command -v`). Hand pi diffs as files (`jj diff … > .doctrine/state/slice/031/runs/<name>.diff`) · tool limit · decided
- charter C · RV-148 F-3, RV-149 F-2/F-3 repaired per the user rulings (683cbb6f); `selection-at` asserts its inputs; each repaired test fails under a mutant (`.doctrine/state/slice/031/mutants/`) · rulings · decided
- charter C · RV-151 F-2..F-6, F-9 repaired by hand (small test edits; mutants show F-2/F-3/F-4 tests can fail) rather than through pi · cheaper than a brief · decided
- charter C · RV-151 F-1: PHASE-03/EX-10's "the DEC-073 collapse test passes unchanged" is wrong under the design (unstamped root rebuilt and missed); plan text not edited (no append-only plan-note verb) · for /audit and /reconcile to correct EX-10 · deferred
- charter C · RV-151 F-8 (`move-selection` in `src/model/direction.lisp` re-walks the lineage) tolerated: outside the slice's files, cohesion only · for the audit's slice-wide review · deferred
- charter C · RV-151 F-7: forward note into the PHASE-04 sheet (`release-run` finds the old home by `item-in-tree`; `with-params-of` retired or rebuilt on it) · decided
- charter C · RV-151 left active (await raiser) for the user's Codex verify pass · decided
- PHASE-04 · Sonnet capsule-worker for the red tests · orchestration § Model use (exact trees and outcomes) · decided
- PHASE-04 · `with-params-of` rebuilt on `item-in-tree` (RV-151 F-7 forward note), name kept · one cross-version lookup; behaviour unchanged · decided
- PHASE-04 · `applies-p` test helper and `tabs-over-empty` kept local to `t/span.lisp` (one file uses them) · STD-003 asks `t/fixtures/` for shared support · decided
- PHASE-04 · RV-152 F-3 (`release-run` has no path for a gathered container FN removed) tolerated · design rules the miss out; PHASE-05's property covers run moves · decided
- seat · INCIDENT: at 23:14 `main`/`stable` were set to the base merge `a6a05795` (a promote, not by this run). The seat's 23:47 rebase of that merge (onto SL-029 `531a3a9f`) rewrote it to `875c885a`, and jj carried both bookmarks along: local `main`/`stable` now include SL-029 `6616bd11`/`531a3a9f`, which the promote did not. Not pushed (origin at `4769a65b`). Seat no longer rebases the base merge; restoring the bookmarks is the user's call · escalated
- seat · SL-029 closed (`2d2af19e`, `7d8c62af`, doctrine only, not on main); not merged in while the bookmark question is open · deferred
- charter D · RV-148/RV-149: verified all eleven findings, not only the three charter C fixed, so both ledgers could conclude · same verifier, no extra cost · decided
- PHASE-05 · the move oracle reads one fact from the result: whether the root's rule changed (only a root wrap changes it); not an id · simulating `tree-move` would copy the code under test; Opus review agreed · decided
- PHASE-05 · the move oracle abstains on a strict ancestor the run's leaving could leave empty or collapsible (where the run lands is the move's decision); every other ancestor must survive · RV-153 F-1 bound; design § Properties gives no rule for a move's old holders · decided (flag for audit)
- PHASE-05 · a third root generator (lone opaque containers) widens the property's inputs so the occupant branch is reached 32 times, not once · RV-153 F-2; inputs widened, none narrowed · decided
- PHASE-05 · RV-153 F-5 (unit 6.1 s over its 5 s budget, 5.8 s before the phase) tolerated · for the audit's slice-wide review · deferred
- PHASE-05 · RV-153 F-8 tolerated: on EX-6's fixed trees anchor- and parent-anchored re-finds agree; the property and EX-8 catch parent-anchoring · decided
- user · bookmarks: "I just want all the work on the main line ultimately" (2026-12-14) — main/stable stay at `875c885a`; no restore. Landing remains the user's · ruling
- seat · between D and E: rebased the SL-031 stack only (`09c8cbbb` and descendants) onto `875c885a` (main) + SL-029 close `7d8c62af`; the base merge and main untouched · SL-029 closed, ruling above · decided
- PHASE-06 · EN-2 re-recorded on the current stack: all four unchanged; (c) notes SL-029's `drawn-tiers` gating · no difference, so no `/consult` · decided
- PHASE-06 · EX-7 reads two `commands.lisp` hunks outside L1 (the second is the user-allowed RV-148 F-3 line), against the criterion's "only `edit-through-seat-selection`" · ruling covers it; criterion text for `/audit` to reconcile · deferred
- PHASE-06 · RV-154 F-2 fixed (four tautological checks removed; unit 14730 → 14726); F-1 tolerated (unreachable `nth nil` in `selection-in-tree`, invariant-backed) · decided
- PHASE-06 · integration 86.8 s over its 75 s budget (exit 0) · for the audit's slice-wide review, with RV-153 F-5 (unit 6.1 s over 5 s) · deferred
- post-PHASE-06 · RV-151 F-3 contest upheld: test renamed `a-move-through-a-void-selection-moves-the-window-and-selects-it`, now calls `move-selection` and asserts the kept selection applies at level 0 on the window (`e9b64add`); 3 mutants red; RV-151 left await=raiser for Codex · test-only repair of a recorded finding, no production change · decided
