# Notes SL-029: A pinned context shown over the current context: one composed display plan, drawn through floats only

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Research, durable excerpt

`research/` is gitignored in place, so the load-bearing findings live here. The
full artefact (threads, legend, raw greps) is `research/research.md`; everything
below was verified against `src/` on 2026-12-11.

**The nine presented-cell reads.** `PRESENTED-CELL` is read outside its own
definition at `wm.lisp:504`, `:560`, `:573`, `:653`, `:675`; `seat.lisp:152`,
`:249`; `drag.lisp:20`, `:55`; `context.lisp:71`. All mean "the cell this pass
is for". This is the audit surface of the composition, and the design's choice
between "readers take the plan" and "`PRESENTED-CELL` becomes a stack" is
measured here.

**`PRESS-STRIP` is the observable case.** `seat.lisp:145` guards on
`(eq cell (STRIP-ACTIVATION-CELL activation))` against `(presented-cell wm)`,
and each chrome item carries the cell it was built from. So a press on the
pinned tier's strip is dropped unless the presented cell resolves to that tier:
per-item cell identity must survive composition.

**Chrome stacking is a global bucketing, not an order.**
`chrome.lisp:1016` raises all floating rings before all floating windows.
Pairing each float with its own rings and bars and sorting by (tier, then float
order) satisfies DEC-182 within a tier, DEC-242 on intersecting floats, and
ISS-032 at once — so ISS-032 rides along.

**Evaluation takes a cell, so a floats-only tier has no constructor.**
`EVALUATE-CELL` (`cell.lisp:246`) and `REPLAN` (`cell.lisp:271`) take a cell;
what they use is (tree, floating list, area, history, style, camera). Lean:
generalise the pair, keep `REPLAN`'s empty-plan-then-store discipline.

**`MOVE-TO-CONTEXT` already carries the layer.** `context.lisp:344`; the
detach-only branch is its third `cond` clause; `TOGGLE-FLOATING-IN-CONTEXT`
(`:286`) floats a named window in a named context lifting the box from that
context's rule plan. Together they are the whole of `pin`; no new primitive.

**Tidy is the destructive failure mode.** `TIDY-CONTEXTS`
(`context.lisp:179`) removes contexts from the list and their cells'
memberships go with them; `CONTEXT-BLANK-P` (`:41`) exempts named contexts, so
today a pad would survive by accident of naming (DEC-252).

**Line drift in RFC-003.** `CLICK-FOCUS` is `seat.lisp:117` (and already reads
`SHOWING-CELL`, so SL-025 landed); `SEND-FOCUS` `seat.lisp:239`;
`RAISE-OPERATIONS` `chrome.lisp:1016`; `SHOW-ZOOM` `plan.lisp:1186`;
`ADD-FLOATING` `cell.lisp:202`. Design cites the code, not the RFC.

**`SHOW-ZOOM` hides every other entry for both zooms** (`plan.lisp:1186`), so a
maximised window hides the pinned tier after this slice. IMP-128's known
regression: state it in the design, do not fix it here. **Superseded:** DEC-259
resolves zoom inside a tier, so the pin stays above a maximised base window.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-14 · closed · reconciled (RV-147 outcome, REV-031)

### Produced

- PHASE-01..14 done: workspace line `b1e47324..ed372442`; source delta
  `d7531964..bba3a91d`. Per-phase reviews RV-127..130, 132, 133, 135,
  137..139, 143..146; checkpoints RV-131, RV-134, RV-142.
- DEC-252 to DEC-273, less DEC-254 (SL-030's); design.md locked; commitment
  ledger with execution variances appended at audit.
- RV-147: the audit; its § Reconciliation Outcome records the reconcile.
- REV-031 (done): SPEC-001, PRD-001, PRD-002. Dated notes on DEC-115, DEC-182,
  DEC-252, DEC-256, DEC-259. CHR-032 resolved; IMP-128, IMP-114 updated.
- IMP-144 (a second seat's focus); IMP-128 carries RV-147 F-7 (outlines above a
  fullscreen tier).
- `~/.config/orrery/commands.lisp`: `pin`, `unpin` (PHASE-11).

### Learned

- Quotient patterns from this run: QUOTIENT-META.md.
- A test that sets a seat slot after the fact can build an unreachable state
  (RV-137 F-1). Reach states through commands:
  mem.pattern.orrery.reach-seat-states-through-commands.

### Open

- IMP-114 stays `started`: the pad slot is SL-030's. REQ-017 stays pending.
- IMP-128: the fullscreen half, with RV-147 F-7's outline note.
- IDE-028: revisit the selection outline's cell (RV-147 F-4).
- Format 3 resets the user's saved state once on first start (DEC-194).

### Declined from the Codex review

- Limiting the switcher to windows actually visible. Super+Tab reaches windows
  behind a tab or a zoom today, and choosing one reveals it.

### Further review

None needed before the lock. RV-122 took three rounds from Codex and Deepseek:
ten findings, all verified, with fewer and narrower ones each round and none that
changed the architecture. The edits since the last verification are one word in
*Focus* (the reviewer's own suggestion) and the scope text. What a later pass
should probe is the code: the display under a failed evaluation, focus as a
window changes tiers, and chrome under fullscreen against a real river.

### Review passes

- 2026-12-13 · RV-123 · Quotient `read` (DeepSeek Flash), $0.00054. The
  confinement probe confirmed the design was readable and the required CLI
  tools were available.
- 2026-12-13 · RV-123 · Quotient `review` (DeepSeek Flash), $0.03788. The
  independent pass checked DEC-270 and DEC-271 against zoom, chrome, drags,
  focus and restore. Findings are on RV-123. River's fullscreen reparenting
  follows the render node list order, so redrawing a lower tier's shell
  surface alone does not move it above a fullscreen pin.
- 2026-12-13 · RV-126 · Quotient `review` (DeepSeek Flash), $0.02709
  across two attempts. The first stopped at its context limit and the
  continuation timed out. The findings rely on the direct design and source
  review.
- 2026-12-13 · PHASE-02 · Quotient `implement` (DeepSeek Flash): red
  (fixture + 24 tests, $0.13; its tidy test used a non-blank pinned context,
  so could not catch a tidy collecting it: fixed by the orchestrator), green
  (timed out at 900 s on a suite hung by an id test's scripted generator,
  $0.06; continued, $0.04), repair ($0.01). `judgement` oracle ($0.05) and
  RV-129 review ($0.09) in parallel; phase total about $0.38. The review found two tests that could not fail.
- 2026-12-13 · PHASE-13 · Quotient `implement` (DeepSeek Flash): red tests
  ($0.10; its T6 as specced could not fail, it said so and built a stale state
  instead), green ($0.088; added a source fallback for windows the WM does not
  have, to save a test fixture: removed by the orchestrator, and it left one
  commit test without `*wm*`), fixture refactor ($0.007), RV-135 repairs
  ($0.02). `read` oracle and `judgement` review (RV-135, 9 findings: one major,
  a commit test that could not fail) in parallel. Phase total about $0.25.
- 2026-12-13 · PHASE-04 · Quotient: `research` recon and breakdown ($0.04);
  `implement` red tests (hit the 60-request ceiling, continued; $0.13; bent
  three test names to carry VT keywords, P2 expected a keyboard-less base tile
  raised), green (ceiling, continued; $0.11; added a raise fallback to satisfy
  P2: removed by the orchestrator), RV-137 repairs (ceiling, continued;
  $0.11). `judgement` review RV-137 (7 findings; F-1 major: the suggested
  selection cell hides a committed run's outline) and two `read` oracles (the
  first hit the ceiling unanswered). Phase total about $0.6.
- 2026-12-13 · PHASE-06 · Quotient `implement`: red tests (60-request ceiling,
  continued; $0.22), green ($0.06; claimed the `write-float-box`
  change without making it: fixed by the orchestrator). `judgement` review
  (RV-138, 8 findings; $0.06) and `read` oracle ($0.015) in parallel. Phase
  total about $0.35.
- 2026-12-13 · PHASE-07 · Quotient: `implement` recon drafted the site table
  ($0.05); red tests (ceiling, continued; $0.14; one wrong mark form), green
  (ceiling, continued; $0.15; a nil-means-unfiltered `sibling-step` fallback and
  out-of-spec bar changes: the first replaced, the second kept behind one
  predicate after RV-139). `judgement` review (RV-139, 12 findings; $0.06) and
  `read` oracle ($0.02). Phase total about $0.42.
- 2026-12-13 · CKPT-3 (RV-142) · Quotient `review` ×3 (cohesion $0.066, layering $0.048, tests $0.081; all final, ~2 min each), `implement` test refactor (60-request ceiling, continued; $0.08 + $0.009). Two of the 21 raised-by-pi claims were dropped as settled or deliberate (the write-float-box test, RV-138; the visited-pinned guard), one as a contract test (ABOVE NIL). pi's R3 correctly reported a site its fixture could not serve instead of bending it. Total about $0.29.
- 2026-12-13 · PHASE-08 · Quotient `implement`: red tests (60-request ceiling while balancing parens by python rewrite, continued; $0.18; moved the restore helpers into a new t/fixtures/restore.lisp; wrote one partition assertion contradicting D6, which green corrected), green ($0.09; no claimed-but-missing change; restored a pinned context at the saved ordinal 0 instead of none: fixed by the orchestrator), test repairs after RV-145 ($0.04; ran commands outside `with-manage-config`: rewrapped by the orchestrator). `judgement` oracle + review in one run (RV-145, 9 findings, $0.04, final within 18 requests). Phase total about $0.36.

## Implementation run

Seat: `/super-orchestrator` (Opus), 2026-12-13, unattended. Working plan:
`orchestration.md` (not binding; design and `plan.toml` outrank it).

- **Workspace**: jj workspace `sl-029` at `.worktrees/sl-029`, based on
  `b1e47324`. `.envrc` copied, `direnv allow`ed; `CL_SOURCE_REGISTRY` names
  the workspace. All work happens here; the main copy is other sessions'.
- **Host gate** (authoritative), from the workspace root:
  `nix develop -c just gate` — baseline green, 13279/13279, lint 0 warnings,
  23 s. `nix develop -c just integration` — 1104/1104, exit 0, 84 s (its
  "over its 75 s budget" line is advisory). Never run a host gate and a pi
  compile at once (shared `~/.cache/common-lisp`).
- **pi**: `cwd` = `/home/david/dev/orrery/.worktrees/sl-029` on every call.
  `read` form is read-only (expected). pi has no `nix` and cannot see
  `~/.config/orrery`: config loads and edits are the sub-orchestrator's.
  A pi green is a hint; the host gate is evidence.
- **Doctrine in the workspace**: phase sheets materialised with
  `doctrine slice phases 29 -p .`; slice status flipped `started` with
  `-p .` (writes `slice-029.toml` here). Phase flips: `doctrine slice phase
  29 PHASE-NN --status … -p .` in the workspace. `record-delta 29 PHASE-NN
  --commit <sha> --force` after the `completed` flip. Mint review/backlog
  ids only after comparing with the main copy's highest id (memory
  `mem.pattern.jj.slice-in-own-workspace`).
- **Where `-p .` writes** (checked at PHASE-01's first flip): phase status
  goes to the workspace's own `.doctrine/state/slice/029/phases/` (gitignored);
  the main copy's state is untouched. Run every phase verb from the workspace.
  `record-delta … -p .` is the exception: it resolves the source-delta registry
  to the main copy (`/home/david/dev/orrery/.doctrine/state/slice/029/boundaries.toml`,
  gitignored) and `verify-vt` reads it from there, so VTs show UNATTRIBUTABLE
  until the delta is recorded. Review ids reserve through shared git refs
  (`refs/doctrine/reservation-local/RV/*`), so minting from the workspace is safe.
- **VCS**: jj. Path-scoped commits (`jj commit -m … <paths>`), source then
  `.doctrine` separately. Never `git stash`/`checkout`, never `-A`.
- **Environment**: background tasks enabled (spawns wake their parent);
  spawn depth unset (sub-orchestrators may spawn capsule-workers).
- **User rulings (2026-12-13)**: Codex `gpt-6.2-sol` checkpoint reviews
  after PHASE-03 and PHASE-05, each brief telling Codex to read `quotient
  help leash` and run 2-3 pi threads (workspace cwd) as inputs to its
  synthesis; a pi-only structure checkpoint after PHASE-07. PHASE-11's VH-1
  is the user's own check: leave it open, do not block. Do not move
  `main`/`stable`, do not run `just promote`. Halt before `/audit`.

## Autonomy log

One line per envelope decision: phase · what · why · tier
(decided / deferred / escalated).
- PHASE-01 · rewrote t/zoom.lisp `a-maximised-tile-with-the-focus-hides-the-floats` → `…-leaves-the-floats-drawn` · EX-4's class (a float under a maximised tile) · decided
- PHASE-01 · RV-127 F-7 (plan-layer per entry, O(windows × floats)) tolerated · a handful of floats; one named layer reader · decided

- PHASE-14 · plan slot `zoom` renamed `zooms` (alist, ≤1 per layer) with `plan-zooms` as the "any zoom" reader · EX-2 requires `plan-zoom` gone; a design-named reader (`plan-zoom-of`) kept · decided
- PHASE-14 · shadows stay off under any zoom until PHASE-03's per-tier shadows · design.md:404-407 places shadows per tier, which needs tiers · decided
- PHASE-14 · RV-128 F-6 (three EX-3 tests restate today's rule) tolerated · EX-3 asks for them as guards · decided
- PHASE-02 · pinned context's ids minted last in `initialize-contexts` (after the tidy) · keeps the sequence's ids; only later mints shift by two (EX-12 asks the phase to decide) · decided
- PHASE-02 · `rename-context` refuses a context outside the sequence; `name-context` keeps `check-context-member` · design says the pinned context has no name, and its table keeps every op but four on `check-context-member` · decided
- PHASE-02 · restore builds a fresh pinned context (`build-restore`), not the constructed one · design: "by restore when the saved file has none"; ids from the advanced minter · decided
- PHASE-02 · RV-129 F-2, F-6, F-7, F-9 tolerated; F-3 → PHASE-08, F-12 → PHASE-09 · see RV-129 responses · decided
- PHASE-03 · `show-zoom` takes OWNS-P and `replan :owned` passes its cell's held windows (the "no tier of its cell holds" half of PHASE-12/EX-1) · the objective says "`show-zoom` told the windows its cell's tiers own"; the higher-tier half and client informing stay PHASE-12's · decided
- PHASE-03 · `arrange` replans a shown non-presented cell only when it holds a window or its stored plan has an entry · an existing test expects one evaluation warning per pass; replanning the empty pinned cell would warn twice (rewriting it is outside EX-14's class) · decided
- PHASE-03 · render hides a live window no tier's plan PLACES (EX-3/design say "has") · EX-11's failed-pinned-evaluation case requires it; RV-130 F-4 → reword at reconcile · deferred
- PHASE-03 · `two-zoom-plan` fixture gained `:shown-p` so the ownership test feeds a rule plan · fixture only · decided
- PHASE-03 · RV-130 F-10 tolerated · see RV-130 response · decided
- PHASE-03 · float shadows above a maximised tile not restored here · plan.toml puts per-tier shadows in PHASE-04 (EX-4, EN-3 needs PHASE-12/EX-1); PHASE-14's note naming PHASE-03 was a slip · decided

- CKPT-1 · `arrange` replans every shown cell, the empty pinned cell too; the bad-style warning test (`t/cell.lisp`) now expects one warning per shown cell · RV-131 F-19: the locked consumer table and PHASE-03/EX-7 say each shown cell; the PHASE-03 skip above kept one test's count at the design's expense. Supersedes that line · decided
- CKPT-1 · `context-layers` (by role) is the one layer policy; `cell-layers` and `check-tiles-drawn` read it · RV-131 F-3; keeps the named symbols and contracts · decided
- CKPT-1 · `steppable-context` split out of `resolve-sequence-context` for `switch-context` · RV-131 F-17; command contracts kept · decided
- CKPT-1 · RV-131 verified as raiser by Codex on resume (not by the orchestrator) · keeps raiser and responder apart · decided
- CKPT-1 · RV-131 F-5..F-14, F-21 are forward notes: phase sheets + § Checkpoint 1 forward notes; none renames a design-named symbol, so nothing deferred to audit · decided
- CHARTER-D · RV-129 brought to `done`: F-2, F-6, F-7, F-9 (tolerated) and F-3, F-12 (follow-up, recorded under PHASE-02 notes) verified as raiser; the raiser verify had been missed at PHASE-02 · bookkeeping only, no unverified finding · decided
- PHASE-12 · one ownership calculation: pure `covering-windows` (display.lisp, exported) feeds `compose-display` and `owned-windows-by-cell` (context.lisp; one list per shown cell, built once per arrange); `display-tiers` extracted for `wm-tiers` · RV-131 F-5, RV-132 F-2; contracts of `replan`, `show-zoom`, `compose-display` kept · decided
- PHASE-12 · EX-2's client informing needed no code: the composed base tier omits the window, so `zoom-operations` over `wm-tiers` tells it once · design: "the base sends nothing for a window it does not own" · decided
- PHASE-05 · no seat→WM back-pointer: pi's first green added a `wm` slot to the seat (a struct change the design does not name; it gives the seat one slot, the active cell); replaced by `&optional (wm *wm*)` on `seat-focus-history`, `seat-focus`, `take-focus`, `user-focus`, `click-focus`, `entry-position` · design's readers take `(wm *wm*)` (`active-cell`, `showing-cell`) · decided
- PHASE-05 · EX-11: the seven existing t/ call sites outside a `*wm*` binding pass the WM in place of the dropped cell argument (listed in PHASE-05 notes), not only drop it · `take-focus` resolves the cell from the WM; without one it changes nothing by design · decided
- PHASE-05 · `owned-windows (wm cell)` replaces `owned-windows-by-cell`: one rule (`covering-windows`) for composition, arrange's `:owned` and `seat-focus-history`; a cell not shown is reckoned as if presented · RV-131 F-6 forward note; EX-3 "by the same function composition reads" · decided
- PHASE-05 · `seat-focus-history` keeps an occurrence of a window no cell holds (stale; today's behaviour) · the design filters windows the cell holds; RV-133 F-8 → state it at reconcile · deferred
- PHASE-05 · `forget-occurrences` clears the active cell when the FILTERED history there is empty (design says "remembers nothing more") · RV-133 F-3: a non-owned remainder would let the next pin take the keyboard, which the clearing exists to prevent · decided
- PHASE-05 · two red tests corrected before green: the focused-pin test read the presented cell before the switch; the covered-tab test asserted a hidden tab had no entry (it has an invisible one) · both contradicted design.md:514-519 / the plan model · decided
- PHASE-05 · RV-133 F-4 → PHASE-13 (commit writes the active cell), F-7 → PHASE-04 (chrome reads keyboard-focus); written into those sheets · decided
- PHASE-04 · suggested: selection outline's cell = `focused-cell` (from `keyboard-focus`), not matched by the selection's stored tree; an alternative is open if it doesn't depend on the stored tree (IMP-058), and must be reported to the user · decided (seat; user 2026-12-13: a suggestion, not a ruling)
- PHASE-04 · container ids are unique across cells · user, 2026-12-13
- reconcile · design.md:363 chrome row: define "the cell they belong to" for the selection as PHASE-04 implemented it · deferred
- CKPT-2 · RV-134 F-10 (attaching the focused pin to the current context gives the keyboard to another base window) → PHASE-11 forward note, not repaired now · explicit attach/move of a pin is PHASE-11's scope (DEC-266/268, its EX-1 table), and the focus outcome must be settled with DEC-263's unpin outcomes · decided
- CKPT-2 · RV-134 F-4 fixed as membership-only tiers (`cell-tiers :plans nil`); one ownership answer shared across a whole arrange not done · no plans are built now, so a recomputation is a tree walk; a per-arrange cache adds state · decided
- CKPT-2 · RV-134 F-1: the switcher's fallback narrowed to stale windows (no cell holds them), the stale rule `seat-focus-history` already uses · design.md:533-539 offers only occurrences in the cells showing their window · decided

- PHASE-13 · `pending-candidate` (src/wm/seat.lisp) is the one resolver; without a WM it answers the snapshot's candidate, as `seat-focus-history` is unfiltered without one. pi's further fallback (a window the WM does not have) was removed; `switch-window-fast-tap-toggles` now gives its windows a tree · a test accommodation does not belong in source · decided
- PHASE-13 · `effective-history (history candidate)` raises the candidate even when HISTORY lacks it; `effective-history-candidate-missing-from-history` replaced by a NIL-candidate test and an absent-candidate test · a window pinned while it is the candidate has no pinned occurrence yet (EX-1) · decided
- PHASE-13 · `active-cell` answers the candidate's cell during a switch, so `take-focus` in another cell ends the switch (new test, RV-135 F-5) · design § The switcher: "`active-cell` answers that cell" · decided
- PHASE-13 · RV-135 F-2 tolerated (T6 builds a stale state directly); F-3 → PHASE-11 forward note · see RV-135 responses · decided

- PHASE-04 · the selection outline's cell is the PRESENTED cell (its tiles tier, read with that cell's own `seat-focus`), not the keyboard-focus cell the seat suggested · RV-137 F-1: a committed run outlives a focus move to a pin (`take-focus` ends the gesture, not the selection; PHASE-07 EX-2), and the pinned cell draws no tiles, so the suggestion would hide a live run's outline. Does not read the selection's stored tree (IMP-058) · decided (reported to the user)
- PHASE-04 · `raise-operations (tiers chrome window cell)`: CHROME is each tier's desired items, parallel to TIERS, so a tier's stack raises only its own chrome; only the tier `tier-focus` names gets the focused raise. pi's fallback raising a keyboard-less cell's most recent tile was removed and P2 corrected · design: "a tier is given the focus only when it holds the focused window" · decided
- PHASE-04 · RV-137 F-2 (outlines from below a fullscreen tier are raised above it; inherited from the one-cell rule) → reconcile note, with IMP-128 · deferred
- PHASE-04 · RV-137 F-4 tolerated: `raise-follows-the-desired-chrome-order` (t/chrome-applier.lisp) now builds a plan holding B, hidden; a planless focus is no longer expressible since `tier-focus` needs membership · decided
- PHASE-06 · swap liveness unchanged (no ownership filter): checkpoint 2 F-5 is a non-issue · the drag's plan is a fresh whole-cell plan and the stored plan is unfiltered (`replan`'s `:owned` filters zooms only), so `same-tiles-p` holds with a covered tile; T9 stays as a guard (RV-138 F-5) · decided
- PHASE-06 · `strip-focus-window` picks the first owned window under the strip in TREE order (`item-windows`) · EX-5 says "the first window under the strip"; history order was the alternative · decided
- PHASE-06 · RV-138 F-2, F-5..F-7 tolerated; `write-float-box` reading its cell's inputs is unobservable (area and style are WM-wide), EX-4 met by inspection · see RV-138 responses · decided
- PHASE-07 · `focused-cell` answers `presented-cell` when there is no seat · `keyboard-focus` answers NIL NIL without a seat; existing seatless `set-rule`/`cycle-rule`/`close-window` tests edit the presented cell · decided
- PHASE-07 · `edit-target-container` chooses its cell by TARGET (`:selection` focused, `:root` presented, a window `showing-cell`) · the design's table puts `set-rule :root` in row 3 and a window in row 2; one function served both · decided
- PHASE-07 · `split` and `carry-items`' source read `focused-cell` (the focus's cell), not `showing-cell` · both act on the focus, row 1; identical for a base focus · decided
- PHASE-07 · `folded-container-rects`/`folded-answer` changed (outside the spec's list): a container's bar stands for its active window when that window has no entry, so a tab group whose active tab is covered stays a directional candidate · RV-134 F-8 asks the resolver to carry window and container for "a strip/bar whose active child may be covered"; design § A covered window: a group may open on a covered first tab · decided
- PHASE-07 · `sibling-step` passes over any sibling holding no owned window (an empty container too) and wraps, as `tree-sibling` does · EX-3 "pass over"; pi's version kept a nil-means-unfiltered fallback, replaced by a default OWNED of every tree window · decided
- PHASE-07 · RV-139 F-7, F-9 tolerated (sibling-step passes over an empty container sibling, reachable only before `normalise`; it reuses `strip-focus-window` and then skips a covered answer) · see RV-139 responses · decided
- PHASE-04 · correction: RV-137 F-1's premise is false — `(setf seat-focus)` stores a new `mru-raise` list and `selection-applies-p` needs `eq` history and focus = the selection's window (DEC-083), so a run is void once focus moves to a pin; the host test built its selection by hand after `take-focus` (t/tiers.lisp:564). Seat ruling: selection outline's cell goes back to `focused-cell` (a selection applies only under its focus, so its cell is the focused cell; design.md:665); RV-137 F-1 reopened as not reproducible through commands; the test drives real commands (focus to a pin → run void → no outline anywhere) · decided (seat, on a pasted analysis the user forwarded 2026-12-13)
- reconcile · design.md:363: the selection's cell is `focused-cell` because a selection applies only under the focus it was made in; revisit with IDE-028 · deferred
- CKPT-3 · RV-137 F-1 correction landed (`c55057fa`): `tier-chrome` outlines only in the keyboard cell's tiles tier, read with the keyboard's window; F-1 reopened, answered aligned, verified, RV-137 `done`. The negative control had to void applicability too (drop the history `eq`) — the presented-cell rule alone draws nothing either, as the two rules agree on every reachable state · seat ruling, carried out · decided
- CKPT-3 · RV-142 F-1..F-3 (commit-switch resolves once, cell-context, drag-finish's own cell) and F-11..F-17 (test fixtures to t/fixtures, a test that could not fail removed) fixed in `02cf2bf9`, `f7b57a1d` · keep every design-named symbol and contract · decided
- CKPT-3 · RV-142 F-4..F-7 tolerated (a cost not a rule; one-argument wrapper; pre-slice code; a test seam over the same tier-chrome) · see RV-142 responses · decided
- audit · RV-142 F-8 (fullscreen cover spelled in tier-chrome and drag-start-site; a pure drawn-tiers fold), F-9 (`&optional (wm *wm*)` spread and NIL-WM branches only tests reach), F-10 (switch-occurrences in the command layer) → the audit's refactoring review: each reshapes a design-named function or a package contract · deferred
- CKPT-3 · RV-142 F-16: t/seat.lisp ~2203 keeps its hand-started switch: it switches over the whole history (the pin a candidate), which the per-cell `start-switching` does not offer · decided
- PHASE-10 · `next-tier-window` defined in src/model/display.lisp, not plan.toml EX-1's src/model/tree.lisp · tree.lisp loads before plan and display (orrery.asd); checkpoint 1 F-11 and checkpoint 3 place it beside the tier readers · decided
- PHASE-10 · `toggle-pinned-focus` and `next-tier-window` share one per-tier choice; the cell-wide entry point `cell-window` (exported) answers the most recent owned window of a cell, else its layout's · design: "from a pin, to the base's focus; from the base, to the most recent pin, else the topmost" · decided
- PHASE-10 · `owned-tiers` (display.lisp, exported) is the one ownership rule; `owned-windows` reads it · RV-143 F-2 · decided
- PHASE-10 · t/context.lisp: two tests asserting PHASE-02's interim `focus-window` refusal deleted (replaced in t/commands.lisp), one rewritten to focus in place · EX-3 lifts that refusal; the refusal stays for a window only the pinned context holds and no shown cell shows · decided
- PHASE-10 · RV-143 F-1 (a stale base occurrence is skipped by the toggle) and F-6 (command-level active-leaf test coincides with the first tile in every reachable state) tolerated · see RV-143 responses · decided
- PHASE-11 · the implicit source is `showing-context` for a named window and `focused-context` for the selection, for every caller, not only with a pin focused · design.md:718 states the rule generally; RV-144 F-1 answered aligned · decided
- PHASE-11 · `with-pin-focus` gives the keyboard back to a pin a command took it from, only when the keyboard was on the pin before (never in the base: DEC-083) · checkpoint 2 F-10; design keeps a pin's keyboard on attach ("it stays pinned") · decided
- PHASE-11 · `pin`/`unpin` written to the user's config (append only, 40 lines), each wrapped in `call-in-wm` like the file's other commands; `unpin` reports by `warn`, the channel `refuse` and today's "now in no context" use · EX-3; DEC-223 · decided
- PHASE-11 · RV-144 F-3, F-4, F-5 tolerated · see RV-144 responses · decided
- PHASE-11 · VH-1 left open for the user; the CLI allowed `completed` with it open · run ruling · decided
- PHASE-08 · an overlay's saved ordinal is 0 and a non-sequence context's ordinal need only be a non-negative integer; a restored overlay takes no ordinal (NIL), as `make-overlay-context` makes it · design.md's example writes `:ordinal 0`; an overlay has no place in the sequence · decided
- PHASE-08 · `fields-problem` gains `&key optional`; `:role` is the one optional context key · EX-1 · decided
- PHASE-08 · the pinned-tile report names each window as `label (id)` at build time · EX-5 "reported by name"; a just-matched window's label may be empty, its id never is · decided
- PHASE-08 · `minted-context` (src/wm/context.lisp) is the one context minter: `add-context`, `make-overlay-context` and restore's `blank-sequence-context` use it · RV-145 F-3; DEC-085's id-then-cell order kept; design-named symbols kept · decided
- PHASE-08 · restore helpers of t/restore.lisp moved to t/fixtures/restore.lisp, with `restored-wm` and the pinned-tile fixture `restored-pinned-tile-wm` (checkpoint 3 / RV-142 F-18) · STD-003 · decided
- PHASE-08 · RV-145 F-1 (report assumes every pinned tile matched), F-2 (demotion spells the slots) tolerated · see RV-145 responses · decided
- CHARTER-I · PHASE-03 VT-1 keyword `make-tier` → `a-tier` (plan.toml) · RV-142 F-15 (`f7b57a1d`) replaced the 12 `make-tier` sites with the `a-tier` fixture (t/fixtures/plans.lisp); t/display.lisp still tests layer split, composition, render operations and zoom ownership (12 tests); verify-vt PASS for every phase but PHASE-09 · decided
- PHASE-09 · the headless "pin on screen" check is river's own pointer hit test (virtual pointer click at the centre of the pin's box, river's window_interaction event), not a screenshot · a grim screenshot needs `grim` in the flake devshell; that flake edit was refused by the auto-mode check, so no new tool was added (user may prefer grim: say so) · decided
- PHASE-09 · the property world runs under `(test-style)` (no float shadow), not `make-style` · the in-memory WM cannot make a shadow buffer; a float's shadow warned "chrome operation … failed" (invariant 0) the first time a generated run had a float · decided
- PHASE-09 · `:pin-attach` (attach a window to the pinned context) stays as a step though src always refuses it · it exercises the refusal; "both placements" is reached by attaching a pin into a sequence context (211 per run) · decided
- PHASE-09 · invariant 11 is checked as state (a floats tier leaves a held, uncovered window undrawn only under its own zoom or its cell's fullscreen; same for tiles) plus a transition (a maximise of a float hides no tile drawn before) · design.md:891-892, 310-314; a live negative control (zoom-hides-p forced true) fails it · decided
- PHASE-09 · the REQ-023 timing session pins one window; each context's expected shown set includes the pin · the matcher wants exactly the shown proxies, and the pin is drawn in every context · decided
- PHASE-09 · RV-146 F-9, F-10 tolerated · see RV-146 responses · decided
- PHASE-09 · fixed PHASE-06's `swap-outline-roles` name collision (unit vs integration) in t/fixtures/drags.lisp, outside the phase's files · POL-002 (EX-5) cannot end green without it; a test-support fix, STD-003, no behaviour change · decided

## Phase notes

### PHASE-01 (source `e6623399`)

- `show-zoom` hides by layer through `zoom-hides-p`; containers and bars are
  the tiled layer's, so they follow `(zoom-hides-p zoom layer :tiled)`. A
  maximised float publishes no title.
- Rewritten existing tests (EX-4, class "a float under a maximised tile"):
  `t/zoom.lisp` `a-maximised-tile-with-the-focus-hides-the-floats`, renamed
  `a-maximised-tile-with-the-focus-leaves-the-floats-drawn`; its float
  assertion inverted. No other existing assertion changed. Fixture-only edits:
  `maximized-b-plans` generalised and renamed `rule-and-shown-plans` (three
  callers renamed, same arguments); `floating-zoom-wm` gained `&key
  extra-tiles focus` with defaults preserving its callers.
- No other existing test failed under the new rule (pi's red run: exactly the
  11 new assertions failed).
- Gate 13312/13312, lint 0; integration 1104/1104. VT-1, VT-2 PASS. RV-127:
  F-1..F-6 fixed, F-7 tolerated.

### PHASE-14 (source `15a600f9`)

- Plan slot `zoom` → `zooms`: an alist `((window . zoom) ...)`, at most one
  per layer, the tiles' first; `plan-zooms` answers "any zoom" (shadows,
  `drag-start-site`), `plan-zoom-of` reads by window. `show-zoom` reduces
  `show-subject-zoom` over `zoom-subjects`. Chrome's two bar readers share
  `maximised-title-p`. `wm.lisp`'s informed-zoom record and `zoom-operations`
  were already per window: unchanged.
- Shadows stay off under any zoom until per-tier shadows land (PHASE-03 per
  design.md:404-407), so floats above a maximised tile cast none meanwhile.
- Rewritten existing tests (EX-5):
  - class 1: `t/zoom.lisp` `a-float-with-the-focus-and-no-zoom-over-a-maximised-tile-shows-no-zoom`
    → `a-float-with-the-focus-over-a-maximised-tile-keeps-the-tiles-zoom`.
  - class 2 (one pair, or the old accessor, read per window / through
    `plan-zooms`, same expectation): `t/plan.lisp` `plan-slots-have-no-writers`,
    `plan-with-keeps-the-bars`, `plan-from-literal-and-plan-literal-are-inverse`,
    `plan-with-keeps-the-tree-and-the-floating-input`, `a-rule-plan-shows-no-zoom`,
    `a-maximized-window-fills-the-rect-of-a-sole-tiled-window`,
    `a-fullscreen-window-takes-the-output-rect`,
    `show-zoom-keeps-every-plan-slot-it-does-not-change`,
    `show-zoom-does-not-touch-the-rule-plan`,
    `show-zoom-of-a-fullscreen-tile-still-hides-the-floats` (PHASE-01's),
    `a-shown-plan-is-current-for-the-inputs-…` (~2728); `t/zoom.lisp` at
    ~60, ~131, ~493, ~557, ~600 (`(null (plan-zoom …))` → `plan-zooms`),
    `a-maximised-float-in-a-plan-of-an-empty-tree-…`,
    `a-fullscreen-float-takes-the-output-rect-…`; `t/drag-session.lisp` ~107.
  - fixture-only: `t/tree-literal.lisp` (`:zoom` → `:zooms`),
    `t/fixtures/plans.lisp` `tiled-plan`. `t/chrome.lisp` needed no edit: its
    zoom reads go through `tiled-plan`.
- New fixture-reusing tests beyond the spec, from RV-128: a fullscreen float
  over a maximised tile shows only its own zoom (negative control: the
  `zoom-subjects` fullscreen guard removed fails it, restored byte-identical);
  a float drawn over a maximised tile cannot be dragged (`t/drag-session.lisp`).
  `subject-tile` and `active-occurrence` share `recent-entry-window`.
- Gate 13359/13359, lint 0; integration 1104/1104; `rg -w plan-zoom src t`
  shows only `plan-zoom-of`. VT-1, VT-2 PASS. RV-128: F-1..F-5 fixed, F-6
  tolerated.

### PHASE-02 (source `c12feccf`)

- Storage: `context-role` (read-only, `:sequence` default), `wm-overlays`,
  `all-contexts`, `pinned-context` (exported from `orrery`),
  `sequence-context-p`, `check-sequence-member`. `make-overlay-context` mints
  the overlay's id, then its cell root's; `add-overlay` stores it.
- **Where the pinned ids are minted (EX-12):** last in `initialize-contexts`,
  after the first context and its tidy, from the WM's minter; on restore,
  `build-restore` mints a fresh one after the saved contexts and
  `install-restore` writes it with the contexts. Construction now draws four
  ids, not two.
- Reader audit (VA-1; `rg -n 'wm-contexts|window-contexts|context-cells|cell-context' src`):
  - sequence: `current-context`, `context-sequence`, `last-visited-context`,
    `find-context` by position, `tidy-contexts`, `add-context`'s ordinal,
    `enter-context`/`remove-context` writes, `sequence-context-p`,
    `reconcile-workspaces` (via `context-sequence`), the `contexts` query,
    `install-restore` (write), `state-snapshot :contexts` (unchanged until
    PHASE-08).
  - every context: `all-contexts`, `context-cells` (so `window-cells` and
    `reap-closed-windows`), `window-contexts` (so `orphans`, `detach`'s and
    `remove-context`'s orphan counts, `adopt-new-windows`, `app-windows`,
    `state-snapshot`'s new-window test), `find-context` by identity and name,
    `context-by-id`, `cell-context` (so `state-snapshot`'s focus: a pinned
    occurrence names a context the file lacks; `built-focus` drops it until
    PHASE-08), `check-context-member`; `focus-window` reads every context
    then takes the first sequence one; the `windows` query lists sequence
    order, then overlays; `workspaces.lisp:127` `find-context` then
    `switch-to-context` (re-guarded by `check-sequence-member`).
- One tile predicate `check-tiles-drawn`: `rg -w` shows the definition and
  four calls (toggle's tiling branch, attach, move-to-context's tiled arrival,
  move-items), each before any change.
- Commands: `switch-context`, `rename-context`, `close-context` refuse a
  context outside the sequence (`resolve-sequence-context`,
  `with-sequence-contexts` over a shared `with-resolved-contexts`);
  `focus-window` refuses a pinned-only window, so `raise-or-run` does and
  spawns nothing (EX-10, interim until PHASE-10).
- Changed existing tests (EX-12), each forced by the pinned context:
  - `t/cell.lisp` `the-default-context-and-cell-use-the-wms-minter` (minter at
    5, four ids), `a-window-id-and-a-container-id-from-one-wm-never-collide`
    (ids +2), `an-id-issued-to-a-closed-window-is-not-issued-to-a-container`
    (scripted generator gains `"p" "q"`; without them it ran dry and the suite
    hung).
  - `t/context.lisp` `a-fault-while-the-destination-tree-is-prepared-…` and
    `a-fault-in-the-final-tidy-…`: build draws 12 ids, fault on the 13th.
  - `t/layers.lisp` `*facade-exports*` gains `pinned-context`.
  - `t/properties.lisp` `observe-contexts`: `:cells` is the sequence's cells
    (invariant 3 compares it with the sequence's length); `:leaves` keeps
    every cell, so the pinned one is checked.
  - `t/restore.lisp` `cell-forms` drops the pinned cell (empty after a
    restore; MRU order kept); the build-writes-nothing test also checks
    `wm-overlays` (RV-129 F-4).
- Fixture (EX-11): `t/fixtures/wm.lisp` `make-pinned-wm` (every
  `make-test-wm` key, `:pinned` floats, default one float `:p`,
  `:pinned-focus`), with `pinned-cell`, `pinned-window`, `register-also`.
- For PHASE-08: `state-snapshot`'s focus may carry a pinned entry (RV-129
  F-3). For PHASE-09: `observe-contexts`' `:leaves` is tiles only, so a pin
  step (a float) would read as `:in-no-cell` (RV-129 F-12).
- Negative controls, each restored byte-identical: `check-tiles-drawn`
  always true → the four refusal tests fail; `tidy-contexts` dropping blank
  overlays → the switch-and-tidy test (pinned blank) and 9 others fail.
- Gate 13492/13492, lint 0; integration 1104/1104. VT-1..VT-4 PASS. pi oracle:
  all EX/VT/VA pass (EX-12/VA-1/VA-4 needed these notes). RV-129: F-1, F-4,
  F-5, F-8, F-10, F-11 fixed; F-2, F-6, F-7, F-9 tolerated; F-3, F-12
  follow-up.

### PHASE-03 (source `ba2ebd86`)

- `src/model/display.lisp`: `tier` (cell EQ-only, layer, plan, windows),
  `plan-without` (entries and bars by subject; PLAN itself when nothing
  omitted), `layer-plan` (tiled: tiles, containers, every bar; floating:
  floats only; zooms per layer), `compose-display` (each tier less the
  higher tiers' WINDOWS), `display-render-operations` (shares
  `plans-render-operations` with `render-operations`, now the one-plan form).
- WM (`src/wm/context.lisp`): `cell-layers` (the one place a cell's tiers are
  decided), `cell-layer-windows` (over model `layer-windows`), `cell-tiers`,
  `held-windows` (reads no plan; read by composition, `arrange`'s `:owned`,
  `showing-cell`), `shown-cells` (current cell, then pinned), `wm-tiers`
  (composed when read; VA-3: no slot, no setf). `arrange` replans the shown
  cells then sends sizes and zoom operations per tier; `render` sends the
  display's render operations and records `wm-rendered-cells`; chrome and
  the raise list still read the presented cell's plan (PHASE-04).
  `drag-start-site`: current cell `member` of `wm-rendered-cells`.
- For PHASE-04: every bar sits in the tiles tier, safe because a float
  publishes no bar; a tiled tier's plan still names its cell's floating
  input, so per-tier chrome must not read `plan-floating` /
  `active-occurrence` on it. Shadows per tier are PHASE-04/EX-4.
- Changed existing tests (EX-14, VA-5), each only to read
  `wm-rendered-cells`: `t/cell.lisp`
  `render-records-the-cell-it-drew-even-with-an-empty-plan`; `t/context.lisp`
  `a-context-switch-leaves-the-rendered-cell-until-render-draws-the-new-one`
  (`eq` on the old accessor → `first`/`member` of the list). No other existing
  test changed. Fixtures: `split-layer-plan`, `two-zoom-plan` in
  `t/fixtures/plans.lisp`; `make-pinned-wm` and friends reused.
- EX-12/VA-1: `~/.config/orrery/extend.lisp` and `commands.lisp` load into a
  fresh image built from this tree (`CL_SOURCE_REGISTRY` = the workspace;
  `bare-plan-inputs` bound), checksum unchanged. Note: without that variable,
  `nix develop -c sbcl` resolves the main copy's `orrery`.
- Negative controls, restored byte-identical: `compose-display` omitting
  nothing fails 5 tests (9 checks); zoom operations sent only for the
  presented cell's tiers fails `arrange-sends-a-maximised-pinned-floats-zoom-request`.
- Gate 13581/13581, lint 0; integration 1104/1104. VT-1..VT-4 PASS (PHASE-12
  VT-1 also reads PASS now: its keywords exist; its behaviour is still
  PHASE-12's). pi oracle: all pass after repair. RV-130: F-1..F-3, F-5..F-9,
  F-11..F-13 fixed; F-4 follow-up (reconcile wording); F-10 tolerated.

### Checkpoint 1 (RV-131, after PHASE-03)

Codex `gpt-6.2-sol` (thread `01a26d5e-93e7-7172-ae15-f459b5a2b3e9`) with
three pi threads of its own (conformance, cohesion, test quality); 23
findings, 1 withdrawn: 7 minor, 15 nit. 11 fixed (`b28ea000` fixes and tests,
`eb065c24` refactors F-3, F-17), 11 forward notes. Codex contested F-3
(`cell-layers` lost its floats-only answer for a cell no context holds) and
F-4 (only the first position/clip compared); both repaired in `70480eeb`,
then verified. Two resumes of the thread. Gate 13595/13595, lint 0;
integration 1104/1104 (on `eb065c24`; `70480eeb` touches neither arrange nor
render's behaviour for a held cell). Negative control: the old arrange skip fails
`arrange-replans-an-empty-pinned-cell-in-the-outputs-area` and the warning
count test. pi `implement` repair ~$0.08 (hit 60 requests, continued).
Changed existing tests: `t/cell.lisp`
`arrange-warns-and-stores-the-empty-plan-when-the-style-is-not-a-style`
(count per shown cell); `t/display.lisp` layer-plan camera, composition tab
bar; `t/tiers.lisp` overlap render; `t/context.lisp` pinned tiling refusal
(box); one test moved to `t/workspaces.lisp`.

### Checkpoint 1 forward notes

Also in each phase's sheet. All phases: `context-layers` is the one rule for
which layers a context draws and where a tile may go; read tiers through
`wm-tiers` / `cell-tiers` / `held-windows` / `showing-cell`, never a raw
`plan-floating` or `cell-tree` walk; filter a plan with `plan-without` (EQ
when nothing is removed). Every shown cell's stored plan is current after
`arrange`.

- PHASE-12 (F-5): one higher-tier ownership calculation for composition and arrange's `:owned`; never subtract only placed entries (revives a covered base zoom when the pin fails).
- PHASE-05 (F-6): `seat-focus-history` filters through live ownership (`held-windows`/`showing-cell`), not plan entries or `placement-visible-p`; stored histories stay intact; `shown-cells` for active-cell fallback.
- PHASE-13 (F-7): one pending-candidate resolver (via `showing-cell`) shared by preview, `seat-history`, `active-cell` and commit; keep `swap-last`'s reader; no history rewrite during preview.
- PHASE-04 (F-8): chrome and the raise order both read `wm-tiers`; pass each tier's plan to the existing `desired-chrome`/shadow path; reuse `floating-raise-operations`' order; one fullscreen-tier predicate shared with PHASE-06.
- PHASE-06 (F-9): `wm-tiers` reversed for drag start; extract hit-tile's frame-plus-ring geometry; fresh swap plan via `plan-without`; drop and outline keep sharing `drag-target`; add the zero-pin drag case.
- PHASE-07 (F-10, F-21): focus/selection via `keyboard-focus`, window edits via `showing-cell`, root layout via `presented-cell`; `focus-in-layer-order` reuses the WM adapter (`cell-layer-windows`) or PHASE-05's coverage reader; one coverage-filtered plan for `neighbour-on`; no per-command pinned-cell exclusion.
- PHASE-10 (F-11): `next-tier-window` and `toggle-pinned-focus` share one per-tier choice; define `next-tier-window` after the tier accessors (plan.toml says tree.lisp, which loads before display: record the path change); don't copy `other-layer-window`'s first-float fallback.
- PHASE-11 (F-12): resolve the implicit source once (`showing-cell` then `cell-context`); reuse `move-to-context`'s outcomes and `toggle-floating-in-context`'s box rules; no open-coded membership, detach or focus cleanup.
- PHASE-08 (F-13): `state-snapshot` walks `all-contexts`; reuse `make-overlay-context` and restore's build/install; never rebuild membership from `shown-cells`/`wm-tiers`.
- PHASE-09 (F-14): drawn geometry from `wm-tiers`, membership from `context-cells`/`cell-windows`, operations from the recorded request streams (fixture readers); require a trace with both placements and one proposal.

### PHASE-12 (source `2fe8367c`)

Zoom across tiers (DEC-271). `covering-windows` (src/model/display.lisp) is the
one higher-tier ownership calculation: `compose-display` subtracts it, and
`owned-windows-by-cell` (src/wm/context.lisp) gives `arrange` each shown cell's
held windows less it, as `replan`'s `:owned`. Ownership is by held windows,
never placed entries, so a failed pinned evaluation still keeps the base
unzoomed. Client informing (EX-2) follows from the existing `zoom-operations`
over the composed tiers.

- Tests: t/display.lisp `covering-windows-answers-what-is-owned-above-each-tier`,
  `show-zoom-shows-no-tile-zoom-for-a-tiles-subject-owned-elsewhere`; t/tiers.lisp
  `a-maximised-and-pinned-window-keeps-the-zoom-its-client-requests`,
  `a-window-maximised-and-pinned-leaves-the-base-unzoomed`,
  `a-window-maximised-and-pinned-shows-no-base-zoom-when-the-pinned-cell-fails`,
  `a-maximised-tile-in-the-pinned-cell-leaves-every-pin-drawn` (guard); t/cell.lisp
  `a-fresh-plan-shows-no-zoom-where-the-stored-plan-shows-one` (EX-1's drag clause).
  No existing test changed.
- Red: the covering-windows test undefined; the maximised-and-pinned tests failed
  on "the base zoomed for a window the pinned cell holds".
- Negative controls (restored byte-identical): `:owned (held-windows …)` in
  arrange fails the three maximised-and-pinned tests; disabling `show-zoom`'s
  ownership filter fails those plus both show-zoom display tests; pi: `fresh-plan`
  through `show-zoom` fails the fresh-plan test.
- Gate 13625/13625, lint 0; integration 1104/1104 (pre-repair tree; the repair
  is a refactor plus tests). Entrance (charter D, tip `2a5dfd8e`): gate
  13595/13595, integration 1104/1104.
- Oracle (pi): EX-1 partial (drag clause untested; fixed as RV-132 F-1), EX-2..EX-4,
  VT-1, VT-2 pass. `verify-vt`: VT-1, VT-2 PASS.
- RV-132 (pi judgement): 1 major, 3 minor, 2 nit, all fix-now, verified, done.
- pi: red ~$0.08, green ~$0.03 (hit its 900 s wall clock running `just perturb`,
  which hangs in pi's sandbox; finished by the host), review ~$0.08, repair ~$0.04.
  Phase total about $0.23.

### PHASE-05 (source `c4be252b`)

Focus across tiers (DEC-253, DEC-261, DEC-263). The seat gains `%active-cell`,
written by `(setf seat-focus)`; `active-cell` falls back to the presented cell
when the slot's cell is not shown; `keyboard-focus` answers (values window
cell), falling back from an overlay with no focus to the presented cell; both
answer NIL for a NIL seat. `seat-focus-history (seat cell &optional wm)` leaves
out a window CELL does not own (`owned-windows`, src/wm/context.lisp, built on
`covering-windows`); the stored history is untouched. `take-focus`/`user-focus`
take `(seat window &optional wm)` and resolve the cell with `showing-cell`;
`take-focus` ends the gesture only when the cell changes. `forget-occurrences`
clears the slot when the seat's filtered history in it is empty.
`enter-context` skips the raise for a seat whose active cell is an overlay.
`send-focus` and `render` read `keyboard-focus`. `switch-occurrences`
(src/commands/commands.lisp) builds the switcher's list (each occurrence in the
cell showing its window, present focus first); `focus-last` takes its second.

- Call sites (EX-11, VA-1). src: commands.lisp focus-in-layer-order, focus-other-layer,
  focus-sibling, focus, focus-in-context (same meaning; focus-in-context now
  focuses a window the pinned cell also holds as the pin), focus-last (meaning
  changed: second of the switcher's list over both shown cells); seat.lisp
  click-focus; drag.lisp press passes its wm. t/ (cell argument replaced by the
  WM): span-commands.lisp:76, :246 (dead `cell` binding dropped);
  context.lisp:2076, :2086, :2087; seat.lisp:1423; commands.lisp:2095.
- Tests: t/seat.lisp § "Focus across tiers (SL-029 PHASE-05)" — EX-7's 13
  cases one test each, EX-1, EX-2, EX-3, EX-4 (no shown cell; cross-cell ends a
  pending switch; same cell keeps a switch or span), EX-5, EX-10 (reads the
  focus_window request), switcher and focus-last; `a-wm-with-no-seats-renders-with-no-keyboard-focus`.
  Fixtures in t/fixtures/wm.lisp: `switch-offered-occurrences`, `switch-offerings`,
  `keyboard-focus-tier`, `is-keyboard-focus-drawn`, `shown-tier-plan`,
  `cross-tier-switcher-wm`; `primary-focus` now answers `keyboard-focus`.
- Negative controls (restored byte-identical): no ownership filter in
  `seat-focus-history` fails 8 tests (covered fallback, both tab-group cases,
  restored tile, focus-last, pinning the focused window, switcher, new-window
  placement); `take-focus` always ending the gesture fails the same-cell test and
  `focus-other-layer-while-the-switcher-previews-a-float-leaves-the-preview-in-place`.
- Gate 13796/13796, lint 0; integration 1104/1104. The first integration run
  failed (`STOP-WHILE-EATING`: `render` → `keyboard-focus` of a NIL primary
  seat), which the unit gate missed; fixed as RV-133 F-1 with a unit test.
- Oracle (pi): every EX/VT passes; `verify-vt` VT-1, VT-2, VT-4 PASS.
- RV-133 (pi judgement): 1 major, 4 minor, 3 nit; 6 fix-now, F-4 → PHASE-13,
  F-7 → PHASE-04.
- pi: recon ~$0.02, red ~$0.14, green ~$0.17 (two continuations: 60-request
  ceiling spent on reading; a brief told it to run `jj`, which is a JSON tool in
  its sandbox), review ~$0.12, repair ~$0.05. Phase total about $0.50.
- Second Codex checkpoint is due now (user ruling); not run in charter D.

### Checkpoint 2 (RV-134, after PHASE-05)

Codex `gpt-6.2-sol` (new thread `01a26db0-5e13-77b1-bdf3-ac2a8e53ba17`, no
resumes: verification, then the contests) with three pi threads of its own
(conformance, structure, test quality); 14 findings: 5 minor, 9 nit. Five
fixed in `b2aba733` (F-1 switcher fallback, F-2 `user-focus` refusal, F-4
membership-only ownership tiers; F-3 and F-9 tests strengthened, each with a
negative control); nine forward notes (F-10 among them, see the autonomy log).
Codex contested F-1 (the background window was never in a shown cell, so the
test could not catch the fallback) and F-9 (visibility only, not the ordinary
rect); both tests tightened in `eef18431` (F-1's negative control: dropping the
stale clause fails it), then verified; RV-134 concluded `done`. pi `implement`
repair ~$0.12 (hit 60 requests, continued). Gate 13818/13818, lint 0;
integration 1104/1104 on `b2aba733` (`eef18431` changes two unit tests only).

### Checkpoint 2 forward notes

Also in each phase's sheet. All phases: focus only through `take-focus` /
`user-focus` (they resolve the cell by `showing-cell` and refuse a window no
shown cell holds, gesture included); ownership is `owned-windows` /
`covering-windows` over membership-only tiers; a stale occurrence is one whose
window `window-cells` finds in no cell.

- PHASE-13 (F-7): a move between contexts must not drop a pending switch's candidate whose window still has a shown owner; test the real move primitive.
- PHASE-04 (F-11): pass the resolved `keyboard-focus` pair through render; focus colour only on the owning tier, from the composed placement; test a shared tab bar whose covered child is the focused pin.
- PHASE-06 (F-5, F-8): drag liveness compares the same ownership-filtered tiles as the drag plan; build one ownership-aware strip resolver (window + container) for PHASE-07.
- PHASE-07 (F-8): `plan-neighbour` reuses PHASE-06's strip resolver; skip an all-covered candidate; keep `press-strip`'s all-covered fallback.
- PHASE-10 (F-6): `next-tier-window`'s active-leaf fallback checks `owned-windows`; else first eligible tile, else skip the tier.
- PHASE-11 (F-10, F-14): attach/move of the focused pin resolves focus after membership settles (`showing-cell`/`take-focus`), keeping DEC-263's outcomes; `toggle-floating` on a pin holds the original window and checks its `floating-entry` in the destination.
- PHASE-08 (F-12): keep `seat-stored-history` in `state-snapshot` and `built-focus`'s membership check; test a covered base occurrence's MRU place after restore and detach.
- PHASE-09 (F-13): drive generated focus through `take-focus`/commands; observe `keyboard-focus` and recorded manage/render results; include a no-owned-window transition.
- PHASE-11 (RV-135 F-3): `move-items-to-context` forgets before it stores the destination tree, so a run moved into a shown cell (the pinned one) loses its pending switch entry, while `move-to-context` (arrival, then detach) keeps it. Order arrival before forget there too.

### PHASE-13 (source `ca59aeb7`)

The switcher across tiers (DEC-264's switcher half). `pending-candidate (seat
&optional wm)` resolves the pending switch's candidate window to its
`showing-cell` at every read; NIL when no shown cell holds it. `seat-history`,
`active-cell` and `commit-switch` read it; `effective-history (history
candidate)` in src/model/switch.lisp raises what its caller resolved (VA-1).
`commit-switch` writes the history and, with a WM, the active cell (RV-133
F-4). `forget-occurrences` keeps a switch entry whose window a shown cell still
shows (RV-134 F-7). `switch-occurrences`, `focus-last`, `swap-last` unchanged
but for the WM passed through.

- Gate 13862/13862, lint 0; integration 1104/1104 (before the RV-135 repairs,
  which touch only `commit-switch` and one reader's argument).
- Oracle (pi `read`): EX-1 12/12 clauses met; EX-2 met, the preview clause
  shown through `keyboard-focus` and `active-cell` rather than `seat-history`.
- Negative controls, each restored byte-identical (sha1 checked): the
  forget-guard removed fails T2, T3, T5; commit without the active-cell write
  fails T2, T4; `active-cell` ignoring the candidate fails T2, T3 and the
  F-5 take-focus test.
- RV-135 done: F-1, F-4..F-9 fixed; F-2 tolerated; F-3 follow-up (PHASE-11).

### PHASE-04 (source `18931a74`)

Chrome and stacking by tier (DEC-260). `raise-operations (tiers chrome window
cell)` appends each tier's `stack-operations (plan desired focused)` (today's
order within a tier: focused tile, frames, unfocused tiled rings, containers,
bars, focused tiled ring, floats with their rings) bottom to top, then
`outline-operations` once; both read `raises-of-kinds`. `tier-focus (tier window
cell)` (display.lisp) is the one focus rule for chrome and raise.
`plan-fullscreen-p` (plan.lisp) is the one fullscreen predicate, for PHASE-06
too. `tier-chrome (wm tiers window cell)` (wm.lisp): `desired-chrome` per tier
plan; focus by `tier-focus` of the primary seat's `keyboard-focus` (RV-133 F-7);
selection to the presented cell's tiles tier; swap drag to its cell's tiles
tier; nothing above the first fullscreen tier. `wm-desired-chrome` joins it;
`render` reads tiers and the keyboard pair once. Shadows follow from per-tier
plans (EX-4). Test helpers shared by t/chrome.lisp and t/tiers.lisp moved to
t/fixtures/chrome.lisp; `one-cell-display`/`one-cell-raise` in
t/fixtures/plans.lisp, tied to `tier-chrome` by a test.

- Selection cell: the presented cell, not the suggested keyboard-focus cell
  (see Autonomy log). design.md:363 gets that wording at reconcile.
- Gate 13931/13931, lint 0; integration 1104/1104 (fresh `nix develop`, after
  the repairs; also green before them).
- VA-1: t/chrome.lisp's old raise tests changed only in their helpers
  (`raised`, `final-colour-at`), plus helpers moved to fixtures; t/plan.lisp
  call sites only; t/chrome-applier.lisp one fixture (RV-137 F-4).
- Negative controls, each restored byte-identical (sha1 checked):
  `plan-fullscreen-p` answering NIL fails the fullscreen pin-chrome test and
  P4; `tier-focus` giving every tier the window fails the shared-tab-bar test
  (RV-134 F-11) and P6; the keyboard-cell selection rule fails the
  run-outlives-pin-focus test.
- RV-137 done: F-1, F-3, F-5..F-7 fixed; F-2 deferred (reconcile, IMP-128);
  F-4 tolerated.

### PHASE-06 (source `09026476`)

The pointer across tiers. `drag-start-site` (src/wm/drag.lisp) walks
`(reverse (wm-tiers wm))`: NIL unless `wm-rendered-cells` equals `shown-cells`
and no shown cell's stored plan is `plan-fullscreen-p`; each tier looked
through must be current (`cell-plan-current-p`, new); a hit answers the tier's
cell and composed plan unless that cell's stored plan has a zoom. `plan-hit-rects`
(plan.lisp) is `hit-tile`'s frame-plus-ring geometry, extracted. `tiers-above
(tiers cell layer)` (display.lisp). `drag-target (drag &optional above)`: none
in an above tier's hit rect, else hit-tests the drag plan less the windows the
above tiers hold; `swap-outlines`/`desired-chrome :above` (from `tier-chrome`'s
`(rest tail)`) and `drag-finish` (`tiers-above` of `wm-tiers`) share it. A base
float's own tier is above the tiles tier, so it is no target by the same rule.
`drag-live-in-p` needs the drag's cell shown and reads its inputs;
`write-float-box` reads `(plan-inputs wm cell)`. `strip-focus-window (window
subject owned)` (tree.lisp) is the one strip resolver for PHASE-07: WINDOW when
owned, else the first owned window under SUBJECT in tree order, else WINDOW
(the pin). `press-strip` accepts any shown cell and focuses through it.

- Gate 14045/14045, lint 0; integration 1104/1104 (before the RV-138 fixes,
  which change `write-float-box`'s inputs, unobservable, and docstrings).
- Oracle (pi `read`): EX-1, EX-3, EX-5..EX-7, VT-1, VT-3, VA-1 met; EX-4 and
  VT-2 gaps fixed (RV-138 F-1, F-8); EX-2's "cell's stored plan, not the hit
  tier's" is held by the existing `a-drawn-float-over-a-maximised-tile-cannot-be-dragged`
  (negative control below). verify-vt: VT-1..VT-3 PASS.
- Negative controls, each restored byte-identical (sha1 checked): the per-tier
  currency check removed fails the every-tier test and
  `a-press-before-the-stored-plan-is-current-starts-nothing`; `press-strip`
  without the resolver fails the covered-strip test; `drag-target` without hit
  rects fails T1, T10 and `a-swap-drag-started-on-a-tile-and-released-over-a-float-swaps-nothing`;
  without `plan-without` fails T2 and T10; `press-strip`'s shown-cells guard
  removed fails `a-press-drawn-from-another-cell-focuses-nothing`; the zoom asked
  of the tier plan fails `a-drawn-float-over-a-maximised-tile-cannot-be-dragged`.
- Tests: t/drag.lisp (4), t/drag-session.lisp (14); fixtures in
  t/fixtures/drags.lisp; strip helpers moved from t/seat.lisp to
  t/fixtures/chrome.lisp and t/fixtures/requests.lisp.
- RV-138 done: F-1, F-3, F-8 fixed; F-4 aligned; F-2, F-5..F-7 tolerated.

### PHASE-07 (source `8d92f61f`)

The command audit (CHR-032, DEC-264). `focused-window` answers the first value
of the current seat's `keyboard-focus`; `focused-cell` (new) its second, or
`presented-cell` without a seat. Stepping passes over covered windows through
`owned-windows`: `owned-plan (plan owned)` (display.lisp, new) is PLAN less the
entries of windows not owned and the bars of containers holding no owned
window; `neighbour-on` hit-tests it and resolves a folded answer by PHASE-06's
`strip-focus-window`; `focus-in-layer-order` steps over `cell-layer-windows`
(replacing its open-coded `layer-windows`, RV-131 F-21) less unowned windows
(`owned-only`, display.lisp);
`sibling-step` takes OWNED (default every window of the tree), resolves each
sibling's window by `strip-focus-window`, and passes over a sibling holding no
owned window. `bar-destination (plan bar)` (chrome.lisp, new), read by both
`folded-container-rects` and `folded-answer`: a strip's `bar-window`, or another
container bar's active window when that window has no entry of its own (a
covered active tab), so directional focus can still enter the group. No pin-resize code change: `edit-float-box` already resolves
`showing-cell`, and PHASE-06's `write-float-box` reads that cell's inputs.

**Classification (CHR-032), as landed in src/commands/commands.lisp**, keyed by
function (lines drift). Every
`presented-cell`, `focused-cell` and `showing-cell` read; src/commands/queries.lisp
reads only `focused-window`.

| function (commands) | reads | acts on | why |
|---|---|---|---|
| `focused-window` (all) | `keyboard-focus`, first value | the focus | DEC-264: a pin with the keyboard is the focus |
| `focused-cell` (all) | `keyboard-focus`, second value; `presented-cell` without a seat | the focus | the cell the keyboard is in |
| `float-focused-p` (guards) | `showing-cell` of the focus | a window | its floating entry; a pin is a float, so selection commands do nothing on a pin |
| `selected-run` (`group-span`, `move-to-*`/`carry-to-*`) | `focused-cell` | the selection | the selection belongs to the focus |
| `selected-run-windows` (`close-window`, `group`, `detach-window`, `attach-to-*`, `toggle-floating`) | `focused-cell` | the selection | as above |
| `edit-focused-window` (`swap-last`) | `showing-cell` | a window | unchanged |
| `focus-in-layer-order` (`focus-next`, `focus-previous`) | `showing-cell` of the focus; steps over owned windows | a window | stays in the focus's layer; passes over covered windows (EX-3) |
| `call-with-previous-window` (`swap-last`) | `showing-cell` | a window | unchanged |
| `switch-occurrences` (switcher, `focus-last`) | `showing-cell` | a window | unchanged; PHASE-10's |
| `focus-other-layer` | `showing-cell` | a window | unchanged; PHASE-10's |
| `close-window` | `focused-cell` (root test and run) | the selection | with a pin focused it closes the pin alone (EX-2) |
| `toggle-zoom` (`toggle-maximized`, `toggle-fullscreen`) | `showing-cell` | a window | reaches the pin through the new `focused-window` |
| `change-selection` (`select-parent`/`-child`, `span-*`, `cancel-span`) | `focused-cell` | the selection | |
| `focus-sibling` (`focus-next-sibling`, `focus-previous-sibling`) | `focused-cell`; history and siblings filtered by `owned-windows` | the selection | passes over covered windows (EX-3) |
| `edit-through-seat-selection` (`unwrap`, `rotate-*`, `mirror`, `equalise`, tiled `grow-*`/`move-*`, `swap-*`, `promote`/`demote`, `group-span`) | `focused-cell` | the selection | its float guard makes each a no-op on a pin |
| `edit-target-container` (`set-rule`, `cycle-rule`, `cycle-root-rule`) | by TARGET: `:selection` `focused-cell`; `:root` `presented-cell`; a window `showing-cell` | selection / layout / a window | design table rows 1-3; NIL cell does nothing |
| `edit-float-box` (float `grow-*`/`shrink-*`/`move-*`) | `showing-cell` | a window | writes a pin's box in the pinned cell (EX-9) |
| `focus` (`focus-left` …) | `showing-cell` of the focus; `neighbour-on` over `owned-plan` | a window | passes over covered windows and all-covered folds (EX-3, RV-134 F-8) |
| `move` (`:history`) | `focused-cell` | the selection | |
| `split` (hint) | `focused-cell` | the focus | float guard: nothing on a pin |
| `group` (`group-left` …) | `focused-cell` (neighbour and tree) | the selection | its neighbour comes from `neighbour-on`, so never a covered window |
| `group-span` (root test) | `focused-cell` | the selection | |
| `run-to-adjacent` (`move-to-*`, `carry-to-*`) | `focused-cell` | the selection | |
| `carry-items` (`carry-to-*`) | `focused-window` (the focus) and `focused-cell` (source) | the focus and its cell | source context's full treatment is PHASE-11 |
| `attach-window`, `move-window`, `raise-or-run`, `focus-window` | `focused-window` only | a window | sources and refusals are PHASE-10/11 (`detach-window` is in the `selected-run-windows` row) |

- Gate 14163/14163, lint 0 (after the RV-139 repairs); integration 1104/1104
  (before them: they touch commands' stepping helpers and tests only).
- Negative controls, each restored byte-identical (sha1 checked):
  `focus-in-layer-order` unfiltered fails the covered-tile stepping test;
  `neighbour-on` without `owned-plan` fails it, the folded-group test and the
  covered-neighbour `group` test; `sibling-step` without OWNED fails the
  stepping test; `focused-window` reading the presented cell fails C1-C4 (six
  tests); `focused-cell` answering the presented cell fails both close tests and C1.
- Oracle (pi `read`): EX-1, EX-9, EX-11, VT-1, VT-3, VA-1, VA-3 met; EX-2's
  `span-backward`/`cancel-span` and EX-3's `focus-left` had no test: added.
- A float box is the window's (`floating-box` ignores its cell), so which cell a
  key resize writes through is not observable; EX-9's test checks the pin's box
  and that the base is untouched (RV-139 F-4).
- RV-139 done: F-1..F-6, F-8, F-10..F-12 fixed; F-7, F-9 tolerated.

### Checkpoint 3 (RV-142, after PHASE-07)

Pi-only (user ruling): three `review` threads (cohesion, layering, test
quality) over `ckpt3-slice.diff` (`b1e47324..24d92f26`) and
`ckpt3-since-ckpt2.diff`; the orchestrator verified each claim before raising.
18 findings: 6 minor, 12 nit. Fixed: F-1..F-3 (`02cf2bf9`), F-11..F-17
(`f7b57a1d`); tolerated F-4..F-7; follow-up F-8..F-10 (deferred to audit), F-18
(PHASE-08). Before it, the RV-137 F-1 correction (`c55057fa`): the selection
outline's cell is the keyboard's again; its test drives `start-span`,
`span-forward`, `take-focus`. Gate 14158/14158, lint 0; integration 1104/1104
on `f7b57a1d`.

### Checkpoint 3 forward notes

Also in each remaining phase's sheet.
All phases: tests read chrome through `desired-chrome-of`/`tier-chromes-of`/`outline-strips` (t/fixtures/wm.lisp) and ring colours through `ring-focus-colours`/`ring-colours-of`/`ring-painted-in-p` (t/fixtures/chrome.lisp); hand-built tiers through `a-tier` (t/fixtures/plans.lisp); WMs through `make-pinned-wm`/`pinned-base-wm`/`covered-tile-wm`; the switcher through `start-switching`/`preview-candidate`. Reach a state through commands (`take-focus`, `start-span`, ...), never by setf of a seat slot after the fact: RV-137 F-1's outline test built an impossible selection that way. New pure decisions go in src/model (display.lisp beside `tier-focus`/`tiers-above`); add no `&optional (wm *wm*)` unless commands call without a WM (RV-142 F-9, deferred to audit).

- PHASE-10: `next-tier-window`'s per-tier choice is pure in src/model/display.lisp beside `tier-focus`, fed by `wm-tiers` and `owned-windows`; `toggle-pinned-focus` is thin over `take-focus`. Reuse `layer-windows`, `active-leaf`, `plan-placement`; offer occurrences through `showing-cell`/`switch-occurrences`, never a second resolver (F-10). Assert chrome with `tier-chromes-of`/`ring-painted-in-p`.
- PHASE-11: resolve the source once with `showing-cell` + `cell-context`; reuse `move-to-context`'s outcomes, `toggle-floating-in-context`, `attach-to-context`/`detach-from-context`/`place-in-context`/`forget-cell-windows`, `attachable-p`/`check-attachable`, `context-layers`/`check-tiles-drawn`; settle focus after membership through `take-focus`. Tests reuse `shown-state`/`is-shown-state-kept`, `committed-run-behind-pin-wm`, `switch-offerings`, `start-switching`.
- PHASE-08: the partition is pure (src/model, beside restart-state); the applier reuses `make-overlay-context`, `build-restore`/`install-restore`/`built-focus`. Add one restore fixture that tiles a window in the pinned context (DEC-257) and rebuild t/context.lisp `floating-a-tile-in-the-pinned-context-is-allowed` on it (F-18). Reuse `saved-state-of`/`context-literal`/`window-literal` (t/fixtures/restart-state.lisp).
- PHASE-09: observe through `wm-tiers`, `keyboard-focus`, `wm-rendered-cells` and the request readers (`arranged`, `rendered`, `manage-sent`, `zoom-calls`); `make-observation` (t/properties.lisp) moves to t/fixtures/ once if a second file needs it. Measure REQ-023 through those readers: `owned-windows` is recomputed per command (F-4); cache only if the bound fails.

### PHASE-10 (source `94ba5818`)

`next-tier-window (tiers history window)` and `cell-window (tiers cell history)`
in src/model/display.lisp share `tier-window`: a tier's most recent owned
window, else `layout-window` (tiles: the plan's active leaf when owned, else
the first owned tile; floats: the last owned, the topmost uncovered).
Ownership is `owned-tiers` over `covering-windows`. `focus-other-layer` goes
round `wm-tiers`; `toggle-pinned-focus` (unbound) targets the presented cell
from the pinned cell, else the pinned cell; `focus-window` focuses a shown
window in place by `user-focus` (so `raise-or-run` does too).

- Fallback change (EX-1): with no window of the tier remembered, today's
  first-in-order becomes the active leaf for the tiles and the topmost float
  for the floats.
- Path change: plan.toml EX-1 names src/model/tree.lisp; tree loads before
  plan/display, so display.lisp (autonomy log).
- Gate 14214/14214, lint 0; integration 1104/1104. Oracle (pi judgement): all
  of EN-1, EX-1..5, VT-1, VT-2, VA-1, VA-2 pass. `verify-vt`: VT-1, VT-2 pass.
- Negative controls: (a) the tiles' active leaf taken without the ownership
  check fails `next-tier-window-answers-the-first-tile-when-the-active-leaf-is-covered`
  and `cell-window-passes-over-a-window-of-the-cell-a-higher-tier-holds`;
  (b) the floats' first instead of last fails 10 tests, the command tests
  among them. Both restored byte-identical (`cmp`).
- RV-143 (pi judgement review, 9 findings: 6 minor, 3 nit): 7 fixed, F-1 and
  F-6 tolerated; done.
- pi: red `implement` ~$0.12, green ~$0.10, oracle + review ~$0.2, repair
  ~$0.01. The review run hit its request ceiling without answering; a
  4-request continuation got the findings.

### PHASE-11 (source `7d75149f`)

`showing-context` / `focused-context` (src/commands/commands.lisp) are the
implicit sources: `move-window`'s source and `detach-window`'s context default
to them (current context when NIL), and `move-items`' run moves from the
focused cell's context. `with-pin-focus` (a macro) wraps attach, move and
detach: when the keyboard was on a pin and the command took it away while the
pin is still shown, `take-focus` gives it back (checkpoint 2 F-10).
`toggle-floating` with the keyboard on a pin: `move-window`, then
`toggle-floating-in-context` if the window floats in the current cell, then
`take-focus`. `move-items-to-context` now stores the destination and the
arrivals before forgetting the source (RV-135 F-3). Given-argument cases needed
no code (PHASE-02's `find-context` by identity and `check-tiles-drawn`).

- Gate 14351/14351, lint 0; integration 1104/1104. Oracle (pi judgement):
  EN-1, EX-1, EX-2, EX-4, VT-1, VA-1 pass; the previous-direction family
  variants are untested (one family body). `verify-vt`: VT-1 passes.
- Negative controls (restored byte-identical, `cmp`): the base guard of the
  focus restore removed fails `attach-window-with-an-explicit-window-attaches-it-to-the-current-context-and-focuses-it`;
  the restore removed fails the pin `attach-window` and the base-holds
  `move-window` tests (re-run after the macro rewrite); the F-3 order reverted
  fails `a-move-between-contexts-keeps-a-pending-switch-previewing-a-moved-window`.
- RV-144 (pi judgement review, 9 findings: 1 major, 4 minor, 4 nit): F-1
  aligned (design.md:718), 5 fixed, 3 tolerated; done.
- pi: red ~$0.16 (hit 60 requests, continued), green ~$0.12, oracle + review
  ~$0.2 (review hit 40 requests unanswered, continued with 4).

**The config change (EX-3).** `~/.config/orrery/commands.lisp`: appended one
section at the end (lines 241-280; nothing above it changed): a `;;;;` comment
block, `pin` and `unpin`. Diff kept at `.doctrine/state/slice/029/config-commands.diff`.
- `pin`: the focused window's showing context is the source; a float moves
  straight to `pinned-context`; a tile is floated first by
  `toggle-floating-in-context` and left alone when no box can be made.
- `unpin`: `move-to-context` from the pinned context to the current one;
  `warn`s "unpin: moved window N into the current context." or "unpin: the
  current context already held window N; only unpinned it."; answers the
  outcome.
- Gaps (names the facade `orrery` does not export): `move-to-context`,
  `toggle-floating-in-context`, `cell-context`, `current-seat`, `window-id`
  (orrery.wm's, inherited unqualified because the file is `in-package
  :orrery`), and `focused-window`, `float-focused-p` (orrery.commands
  internals, reached as `orrery.commands::`).
- Load check: a fresh SBCL with `CL_SOURCE_REGISTRY` naming the workspace
  (`orrery from: …/.worktrees/sl-029/`), `orrery/tests` loaded, then the config's
  `commands.lisp` (not init.lisp: it connects to Wayland). Loaded with no
  warning from the config. Smoke on `pinned-base-wm` (script
  `.doctrine/state/slice/029/config-smoke.lisp`): pin a tile → :MOVED, pinned,
  gone from the base tree; pin a float → :MOVED; unpin → :MOVED, floats in the
  base; unpin a pin the base also holds → :DETACHED, with the matching report.

**VH-1, the user's check (open).** In a session running this workspace's
orrery:
1. Load the config (`(load "~/.config/orrery/init.lisp")` from SLY, or restart
   the session); bind or call `pin`/`unpin` (they are unbound), e.g.
   `orrery-ctl pin` or from SLY `(orrery::pin)`.
2. Focus a tile, `pin`: it floats over the base, and the keyboard stays in the
   base. Focus a float, `pin`: the same.
3. Switch context (`next-context`): both pins stay drawn over the new context.
4. Focus each pin (`toggle-pinned-focus`, or click), `unpin`: it lands floating
   in the current context.
5. Read `unpin`'s report (the warning in the log / `recent-errors`): "moved
   window N into the current context", or, for a pin the current context
   already held, "already held window N; only unpinned it".

### PHASE-08 (source `ec219181`)

- Format 3, no migration: `+restart-state-format+` is 3; the session's
  existing header check reports a format 2 file and starts fresh
  (`a-format-2-file-is-reported-and-starts-fresh`, t/saver.lisp). **The user's
  own saved state resets once on the first start after this lands** (DEC-194,
  design § The file); nothing reads format 2.
- `src/model/restart-state.lisp`: `context-facts` gains `role` (so do
  live- and saved-context; `context-facts-equal-p` compares it); the encoder
  writes `:role` after `:id`; the decoder takes `:role` as the one optional
  key (absent → `:sequence`; not a keyword → refused); `role-ordinal-problem`
  (sequence: positive; other roles: non-negative); duplicate ordinals checked
  among `:sequence` contexts only; ids and names file-wide. Pure
  `partitioned-contexts` (exported).
- `src/wm/restore.lisp`: `build-restore` partitions, reports each note, builds
  the sequence and the saved pinned context with `build-saved-context` (an
  overlay takes no ordinal), else `blank-sequence-context` / `make-overlay-context`;
  `report-pinned-tiles` names the pinned cell's tiles; `built-focus` looks in
  every built context, so the saved history is restored whole, pins included
  (RV-129 F-3 closed), and keeps `cell-holds-window-p` (checkpoint 2 F-12).
  `state-snapshot` walks `all-contexts`, overlays at ordinal 0, history from
  `seat-stored-history`.
- `src/wm/context.lisp`: `minted-context` (RV-145 F-3).
- Tests: t/restart-state.lisp (role round trip, missing role, non-keyword role,
  overlay ordinal may repeat / sequence may not, negative overlay ordinal,
  names/ids file-wide, four `partitioned-contexts` tests, format 3);
  t/restore.lisp (pin restored in its box with no ordinal; keyboard in the base
  with a pin or a pinned base tile first in the saved focus; only-pinned file →
  blank current context; repaired file with a note each and demoted windows
  kept; F-12 history after detaching the pin; snapshot round trip; pinned tile
  reported, hidden, brought back drawn by `move-window`); t/saver.lisp (format 2).
- Existing tests edited: `a-snapshot-holds-the-contexts-in-order-by-reference`
  (t/restore.lisp; the snapshot now holds the overlay, EX-1);
  `floating-a-tile-in-the-pinned-context-is-allowed` (t/context.lisp; rebuilt
  on `restored-pinned-tile-wm`, RV-142 F-18). Fixture literals carry `:role`.
- Negative controls, each restored byte-identical: `partitioned-contexts`
  dropping demoted contexts → 5 checks fail (the repair test); ordinals
  checked across overlays (`sequence-p` always true) → the overlay-ordinal test
  fails.
- Gate 14456/14456, lint 0; integration 1104/1104. VT-1..VT-3 PASS. pi oracle:
  EX-1..EX-7, VT-1..VT-3 PASS. RV-145 `done`: F-3..F-9 fixed, F-1, F-2
  tolerated.
- Seen in passing: `verify-vt` reports PHASE-03 VT-1 FAIL (`make-tier` absent
  from t/display.lisp), from an earlier phase's refactor; not touched here.

### PHASE-09 (charter I)

- Steps added to the context world (t/properties.lisp): `:focus` (focus-window),
  `:float` (toggle-floating), `:maximise` (toggle-maximized), `:pin` (`pin-step`
  → fixture `pin-window`), `:unpin` (`unpin-step` → fixture `unpin-window`),
  `:pin-attach`, `:toggle-pinned-focus`; resolver `:any-context` (sequence +
  pinned) for rename and close-context.
- Invariants 9-14 (`proposal-defect`, `show-defect`, `zoom-defect` =
  `undrawn-defect` + `tile-lost-defect`, `keyboard-defect`,
  `pinned-sequence-defect`, `pinned-tree-defect`), each with a hand-built
  negative-control test. 1, 5 read `cell-windows` (RV-129 F-12); 8 reads the
  union of the tiers. Red: with the old tiles-only reading the first `:pin`
  broke 1, then 5, then 8.
- Required events added: pins, unpins, floats, both-placements (a pin also
  tiled in the presented cell, proposed once that step), pin-keyboard,
  no-owned-focus (transition), maximised-tile-with-pin, maximised-float,
  pinned-refused. Totals per 300-trial run: 245/95/152/211/413/437/184/399/412.
- Live negative control: `zoom-hides-p` forced true (a zoom hides every layer)
  → invariant 11 `:undrawn-without-a-zoom`. src restored.
- Headless (t/context-headless.lisp): `a-focused-window-in-the-pinned-context-
  stays-on-screen-and-takes-typed-text-across-a-switch`. Control: an unpinned
  centred float of context 1 — a click at the output centre in context 2 lands
  on context 2's tile. Then pinned and focused, switch: typed text reaches the
  pin's client file and not the tile's; the click lands on the pin. Neither
  check reads orrery's state. `orrery.asd`: context-headless depends on
  fixtures/pointer.
- REQ-023 with a pin: p95 1.5, 2.1, 1.4 ms (three runs; 1.4 again in the final
  integration run). Bound 50 ms unchanged.
- Gates: gate 14494/14494, lint 0; integration 1112/1112.
- pi: implement ×3 continuations (ceilinged twice), oracle, review (+1
  continuation), repair; ~$0.35. pi misses: passed a context to `cell-tree`
  (self-caught); an always-refused step; events reachable vacuously (RV-146
  F-5, F-6); a copy of `covering-windows`.
- Perturb: the first `just perturb` failed one PHASE-06 test,
  `a-swap-over-a-pin-a-float-or-a-covered-tiles-place-outlines-no-target`:
  t/drag-session.lisp's `swap-outline-roles (wm)` and t/drag-headless.lisp's
  `swap-outline-roles ()` shared a name; perturb loads both suites into one
  image, so the integration one replaced the unit one ("invalid number of
  arguments: 1"). One reader now, in t/fixtures/drags.lisp; drag-headless calls
  it in `in-wm`. No other unit/integration name collision (checked by listing
  every def in both). `bba3a91d`; then gate 14494/14494, integration
  1112/1112, perturb `all: pass`.
- Source delta recorded as the range `d7531964..bba3a91d`; verify-vt: every VT
  of every phase PASS bar PHASE-13 VT-2 (waived by the plan).


## Implementation run — seat summary (2026-12-13)

All 14 phases completed in the workspace line `b1e47324..08e46b68`; halted
before `/audit` (user ruling). Final tree: gate 14494/14494, lint 0;
integration 1112/1112; perturb all pass; REQ-023 p95 with a pin 1.4–2.1 ms.
Reviews: per-phase RV-127..130, 132, 133, 135, 137..139, 143..146;
checkpoints RV-131 (Codex), RV-134 (Codex), RV-142 (pi); RV-137 F-1
reopened and corrected on a seat ruling. No Sonnet/Opus spawns below the
seat. Open: PHASE-11 VH-1 (user); deferred items in the Autonomy log for
`/audit` → `/reconcile`. Landing is the user's.
