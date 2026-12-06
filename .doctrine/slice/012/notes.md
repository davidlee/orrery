# Notes SL-012: Pointer: click to focus, super+drag resize and swap, button bindings in keymaps

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · reconciled, closed · 235ae609

### Produced
- Design + plan: DEC-113..116, DEC-120, DEC-122..134 (DEC-124 amended to `tree-swap-items`); research/research.md; plan.toml 9 phases; commitment-ledger.toml.
- PHASE-01 virtual pointer, held keyboard, `pointer-position` (ed376c41); PHASE-02 buttons in keymaps (6e8a4700); PHASE-03 click focus, `take-focus` (632b9672); PHASE-04 plan inputs, hit test (c668dad4); PHASE-05 pure drag + resize edits (8d83f3c6); PHASE-06 drag session, `drag-resize` (370221c1); PHASE-09 headless resize gesture, F-6 mutations (bb7ab50c); PHASE-07 swap drop, outlines, `swap-last` (c6ebf11b); PHASE-08 cursor theme, default bindings (d9b013df). Doctrine committed separately per phase. Run log: orchestration.md § Run progress.
- ISS-016 fixed (5a96bc77); ISS-007 fixed by PHASE-03.
- Minted: RSK-012 — quick-click stuck grab, accepted for this slice (user, 2026-12-07); IMP-064, IMP-066, IMP-067, IMP-068, ISS-012 at design.
- Gate at d9b013df: test 4826/0, lint 0, integration 864/0, perturb 15/15. verify-vt: all PASS but four keyword variances (§ PHASE-08 run).
- For audit: variance rows and Autonomy log (§ Autonomy log); reconcile list (§ PHASE-08 run → For reconcile).
- Reconcile (2026-12-07): RV-064 § Reconciliation Outcome; REV-013 (PRD-001 pointer); DEC-011/017/120/122/124/127/133 amended; IMP-054, IMP-041, IMP-028 resolved; RV-058 concluded. Close gate: lint 0, perturb 16/16.
- Audit RV-064 (2026-12-07): 12 findings. Fixed in the audit (user choices): a drag command no button press began is refused (F-1, C-17/C-98); no drag starts under a zoom (F-11; QUE-009 answered); PHASE-08 delta re-recorded as d9b013df alone (F-3); EX-8 swap gesture red against mutated real code (F-5).

### Learned
- mem.fact.orrery.pi-sandbox-dev-env — updated: jail `just lint` fails on `nix build`; lint's Lisp half instead.
- mem.fact.orrery.test-helper-names-share-one-package — helper name clashes show only under perturb/style-independence.
- mem.fact.orrery.perturb-is-the-pol-002-gate — run every perturbation row per phase.
- River: op_release only for a release in op mode; one-flush press+release still yields op_release (RSK-012 body, measured).

### Open
- RSK-012 — WM-slow window unmeasured; revisit if seen live.
- Mid-drag zoom behaviour (design § The pointer target) is inferred, untested.

## Design triage (2026-12-06, exploring)

Design run `dr-01a249a2-8a84-7092-943b-9683dd75d7f9`. The map:
`doctrine design tree SL-012`. Evidence: `research/research.md` (load-bear its
✓ rows only).

### Constraining governance

- ADR-002 / DEC-009: pointer events post to the mailbox; the work runs in the
  following manage sequence, where `op_start_pointer`/`op_end` are legal.
- ADR-003: designators, the drag session and the edits are pure L1; adapters
  are thin.
- ADR-004 / ADR-005: drag resize edits params on the current cell's tree
  value; no stored pixel geometry.
- DEC-003, DEC-006, DEC-012: one binding identity, one reconcile step, one
  designator syntax. Buttons extend all three; none gains a twin.
- DEC-023, DEC-028, DEC-032: lineage edits; edge climb with delta as a fraction
  of the moving container's extent; fresh plans for geometry reads.
- DEC-008 / DEC-095 / DEC-104: per-seat MRU focus via `focus-window`.
- DEC-020: an absent window changes nothing.
- CON-001: swap needs a key command.
- POL-001, POL-002, STD-001..003.

### Open questions (inquiries)

- inq-1 button designator: syntax, names, identity; room for wheel names
  (IMP-064).
- inq-2 one binding table for keys and buttons: creation dispatches on type.
- inq-3 drag session: state, lifecycle, start command, grab identity, abort.
- inq-4 resize mapping: which edges, pixel delta to fraction.
- inq-5 swap across containers: the edit, the drop hit test, the key command.
- inq-6 click to focus: which interactions focus, and in which cell.
- inq-7 cursor theme: where it is set and when it is sent.
- inq-8 default bindings and DEC-011's count.

### Risks and assumptions

- Assumption: river sends `pointer_position` before the pressed binding's
  manage sequence, so the position is known at drag start (XML: sent in every
  manage sequence when changed). Check in the headless test.
- Risk: vendored cl-wayland-client may mis-marshal a new message (3aee1b6
  precedent).
- Risk: resize at op_delta rate can outpace client redraws (IMP-054 lockstep);
  accepted unless live testing shows it matters.

### Revision candidates

DEC-017 (amend), DEC-012 (button names), DEC-003 (key-or-button identity),
DEC-006 (note), DEC-011 (defaults), PRD-001 §6 at reconcile.

## Inquiry outcome (2026-12-06)

All questions settled with the user; see the harvest ids. inq-9 (drag
rendering) was raised by the user; inq-10..13 came from a source review the
user pasted (drag origin, invalidation, pointer target, focus parity).
A second source review gave inq-14..17 (session lock, style change,
hit tie-break, click during a switch); a third gave inq-18..19 (stale plan
at grab, grab during lock). ISS-007 is now in scope (DEC-129). Tab-bar click and wheel: IMP-067,
IMP-068 (user, at sufficiency). Sufficiency accepted at rev 28. Notes for drafting:

- DEC-125's swap-last key (Super+Shift+Tab) is provisional: the user will try
  it live; Super+Alt+Tab and Super+Shift+grave are the fallbacks. DEC-125's
  slug symlink still reads "superalttab" (created before the correction).
- The swap outline colours are hardcoded placeholders (DEC-122).
- Verified: plan rects and pointer_position are both global logical coords
  (wm-area includes the output's x/y; :position → river-node-v1-set-position).

## Drafting state (2026-12-06, rev 45)

- User confirmed the `*press*` choice and the revised foundation, on one
  condition: the start guard must also cover unlock. After an unlock, river can
  send `session_unlocked`, the old grab's `op_delta` and a press it scheduled
  while locked, all in one sequence. A start would then replace the deferred
  `op_end` and be skipped. Verified in river: `op_delta` is sent whenever
  `seat.op` exists, before binding presses (Seat.zig manageStart ~898/965);
  deferred requests apply only when unlocked (Seat.zig:1119). The guard reuses
  the existing slot: `op_delta` on a NIL slot sets `:ending` (sec-drag, rev 40).
- All 12 sections are declared. Reading order came from `design adopt` of a
  reordered document (reorder only, every fingerprint unchanged); section order
  follows creation seq, and a batch is created in id order.
- 18 design-target selectors are recorded. `draft.selectors` is discharged and
  `drafting-ready` is declared. drafting→reviewing is ready but **not
  advanced**: that waits for the user.
- Choices made while drafting, not yet seen by the user:
  - Swap outlines are drawn for the primary seat's drag only, matching
    `wm-desired-chrome`, which draws only the primary seat's rings and
    selection.
  - `tree-swap-windows` uses three `replant`s through a placeholder. DEC-124
    said two, but two cannot work when the lineages share containers.
  - `selection-outline` is refactored into `rect-outline`, which the swap
    outlines reuse.
  - Committing the switcher forgets the sent focus, so the switcher also
    takes the keyboard back (DEC-129).
  - `*cursor-theme*` set back to NIL sends nothing; river keeps the last theme.
  - The virtual-pointer fixture is generated from wlr-protocols' XML by the
    vendored cl-wayland-client. This carries the mis-marshal risk (3aee1b6).

## Review state (2026-12-06, run rev 55, design.md materialised at 56)

Stage: **reviewing**. Policy: **adversarial-then-human** (user: "adversarial
then human, with codex reviewing, as many rounds as it takes to converge or me
to waive"). Adversarial ledger: **RV-051** (raiser `raiser`, responder
`responder`).

- Codex (gpt-6.2-sol) ran rounds 1–3 and quota ran out mid-round 4. 11
  findings verified: F-1..F-5, F-7..F-12.
- Round 4 went to an Opus subagent acting as raiser for the six still
  answered: F-6, F-13, F-14, F-16, F-17 (fix-now) and F-15 (**tolerated**:
  resize scale fixed at the grab; a coupled configured rule may move the
  coupled edge against the pointer; steps stay deterministic). See the
  ledger for its outcome: `doctrine review show RV-051`.
- Design changes made in review, which refine accepted decisions and are
  listed in sec-governance for reconcile:
  - DEC-120: one drag at a time in the WM.
  - DEC-127 / DEC-133: the plan records area **and focus history**;
    `plan-current-p` and `drag-live-p` compare them, so any focus change ends
    a drag.
  - DEC-122: the swap outline has its own placeholder width, 3 px.
  - DEC-124: the swap uses three `replant`s through a placeholder.
  Also: a swap tile premise (settle-drags now runs right after arrange;
  fresh-plan at the drop); every use after the grab reads drag-plan;
  container-entry `content` slot; `designator-with-modifiers` for cancel
  buttons; flake.nix gains wlr-protocols; held-keyboard fixture with
  start/end probe keys; one-flush release frame.
- Runbook: review.scope done. **review.selectors**: discharge once the review
  settles (flake.nix was added as a selector). **review.passes**:
  outstanding.

### Next steps (fresh session)

1. `doctrine design resume SL-012 --run dr-01a249a2-8a84-7092-943b-9683dd75d7f9`,
   then `doctrine review show RV-051`.
2. If the subagent contested or raised findings: respond as responder (revise
   sections via `doctrine design apply`, then `materialise`, then `doctrine
   review dispose/amend`). Have a fresh Opus raiser re-check, or Codex if its
   quota is back (`codex:ask --resume` won't find the old thread across
   sessions; start fresh with the RV id and context).
3. When all are verified, or the user waives: the user disposes the pass
   (`review-disposed`, conducted RV-051). Record it on their assent.
4. Human lane: put the 12 sections and the four decision refinements to the
   user; record `section-reviewed` per their assent, discharge
   review.selectors and review.passes, then `design-accepted` on assent →
   locked.

Gotchas: section order follows creation seq, so reorder via `design adopt`
of a reordered design.md (dry-run first). jj: commit only `.doctrine/slice/012`
and `.doctrine/review/051`; the working copy holds the user's unrelated
changes.

## Locked (2026-12-06, run rev 60)

- RV-051 converged: the round-4 Opus raiser verified F-6 and F-13..F-17
  (no new findings). User: "review conducted, design approved", then "yes"
  after seeing the decisions. Recorded review-disposed (conducted RV-051, rev 57).
- review.selectors: src/model/keymap.lisp added as a design-target (sec-impact
  changes it for F-12; it was missing). review.passes discharged.
- The lock gate needs a route on every severe finding. The user chose that
  I act as raiser too, for bookkeeping only: reopened the 12 severe findings, re-disposed
  with routes, re-verified the `review` ones, concluded again (round 5).
  - `review`: F-1..F-4, F-8, F-9, F-11, F-12, F-14, F-15.
  - `demonstrate` F-5 (virtual-pointer client really generated and driven in a
    clean shell) and `control` F-6 (three named mutations the gesture witness
    must reject): left `answered`. /plan must transcribe each criterion
    (cite RV-051 F-5 / F-6) onto the earliest phase meeting its placement
    constraint; the raiser verifies after `slice phases`.
- 24 section attestations (human + adversarial), design-accepted, stage locked.
- Reconcile owes: DEC-120 (one drag in the WM), DEC-127/DEC-133 (focus history
  compared), DEC-122 (own 3 px outline width), DEC-124 (three replants via
  placeholder). See sec-governance.

Next: /plan.

## Planned (2026-12-06)

- plan.toml: 9 phases, ordered 01-06, 09, 07, 08 (PHASE-09, the headless
  gestures and F-6 control, was split from PHASE-06 by RV-053 F-5).
  commitment-ledger.toml: 203 rows, 57 proofs, one variance.
- Variance (user's choice, RV-053 F-2): `*cursor-theme*` lives in
  src/wm/cell.lisp beside `*style*`, not in session.lisp as design.md says;
  the WM-layer manage step may not reference the session layer (ADR-003).
  Ledger row C-99.
- Plan reviews: RV-052 (commitments) and RV-053 (sequencing), both run by
  Opus subagents after Codex exited with status 1 and no output; all 15 findings
  verified. RV-051 F-5 → PHASE-01/EX-2 and F-6 → PHASE-09/EX-2, transcription
  verified by the raiser.
- `slice phases` materialised; verify-vt has no uncheckable mandates; status
  ready.
- Parallel: only PHASE-04/05 beside PHASE-02/03. PHASE-01/EN-2: orchestrator
  lands the flake.nix change and reloads direnv before any worker starts.

Next: /phase-plan PHASE-01, then /execute (or /dispatch).

## Outside amendment: tree-swap-items (2026-12-06)

Source: the user, conveying RFC-002's request (IMP-076, SL-014): author
DEC-124's place-and-weight swap as `tree-swap-items` over any item (a window
or a container), so the selection's movement verbs and IMP-076's container
swap reuse it rather than duplicate it. SL-013 PHASE-06/EX-4 already assumes
the name. Scope held: no container hit test, no selection-aware command.

- Verified against src/model/tree.lisp: `tree-window` excludes only nil and
  `:root`; `lineage` matches any item by `eq`; `replant` takes any item. Two
  traps the construction cannot detect after its first step, so every no-op
  is decided on the original TREE first: `(lineage tree tree)` is `(tree)`,
  and `replant` on a nil lineage returns its new item as the whole tree (so an
  ancestor/descendant pair would collapse the tree to the outer item).
- Ancestor/descendant: returns TREE unchanged, not an error (docstring, test
  name).
- Design run: regressed locked → reviewing (rev 61), design.md adopted
  (rev 62, rev 63 after review fixes). Sections changed: sec-overview,
  sec-governance, sec-swap, sec-impact, sec-verify. Adversarial lane: one pi
  pass over the diff; F1-F3 (ancestor wording, guard ordering, `:root` in the
  docstring) fixed, F4 (DEC-124) met by the record amendment. Review pass
  waived by the user.
- DEC-124: prose amendment appended (`knowledge edit --body-mode append`);
  title and `choice` still say `tree-swap-windows`, as decisions are amended
  in prose.
- plan.toml PHASE-07: objective, EX-1, EX-3, EX-7, VT-1, VT-4, VT-7 re-worded;
  no ids changed or added. Phase sheet objective, orchestration.md rows,
  slice-012.md scope item 5 and commitment-ledger.toml (C-68..C-71, C-75,
  C-90, C-124, C-171, C-196, the refinements row; new C-202 for the guard
  paragraph; five section fingerprints) follow.
- Not touched, outside this slice: SL-014's scope still says PHASE-07 lands
  `tree-swap-windows` (slice-014.md:89); review-052 quotes the old name as
  history.
- Reconcile owes: DEC-124 now also carries the rename and the item domain.

## Implementation run

Seat: /super-orchestrator (Opus 5.5), started 2026-12-06. Order 01 02 03 04 05 06 09 07 08 in seven charters (C1 01 · C2 02+03 · C3 04+05 · C4 06 · C5 09 · C6 07, 08 folded in if context allows · C7 08); halt before audit. Charter plan and standing facts: `orchestration.md`.

User rulings (2026-12-06; tier 1 via the handover): wait for SL-011 to halt (done: its orchestration.md ends "Run halted before audit"); seven charters; Opus reviews PHASE-06 and PHASE-07's `tree-swap-items` and drop only. RV-051, RV-052, RV-053 concluded; do not reopen. C-99: `*cursor-theme*` lives in `src/wm/cell.lisp`. `drag-resize`, `drag-swap`, `swap-last` are `defcommand`s. A socket call to a drag command does nothing (start guard 1); keep the guard, log "refuse instead?" as a variance for audit.

Preflight:
- PHASE-01/EN-2 already done before this seat started: commit 6be44b76 (`wlr-protocols` last in `WAYLAND_PROTOCOL_DIRS`, in dev-tools). `direnv exec .` finds `unstable/wlr-virtual-pointer-unstable-v1.xml`; the jail's read form sees it too. Design run locked (rev 68).
- Host baseline: `just test` 4388 pass / 0 fail; `just lint` 0 warnings; `just integration` 779 / 0; `just style-independence` pass. Known noise in `just test`'s tail: an "undefined variable #:TEST-EXIT-RULE" WARNING from a test that compiles a deliberate `defkeymap` form, printed after the summary; not a failure.
- Host gate command: `direnv exec . just <recipe>` from the repo root (test, lint, integration, style-independence).
- pi jail (quotient forms, probed this session, no form change needed): read form has sbcl, just, wtype, foot, river, rg, network; root read-only. Write form: `just test` 4388 / 0, same as the host. **`just lint` fails in the jail** (exit 127): its first line is `nix build .#orrery-cli` (SL-011 PHASE-07) and the jail has no nix. Workers lint with the Lisp half only: `CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//" sbcl --noinform --non-interactive --eval '(require :asdf)' --load scripts/lint.lisp` (0 warnings on the second run; the first run hit ISS-008). The `nix build` half (shellcheck of `bin/orrery`) is host-only; SL-012 does not touch `bin/orrery`. No jj, no nix, no shellcheck in the jail. `just integration` / `just style-independence` host-only. The jail shares `~/.cache/common-lisp` with the host: never run a host gate and a jail compile at the same time.
- Env: CLAUDE_CODE_DISABLE_BACKGROUND_TASKS unset (spawns run in the background; parent woken by notification); CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH unset (Sonnet/Opus spawns available); permission mode auto.
- Other writers at preflight (`jj st`): uncommitted `.doctrine/` files (backlog 064, memories, observations b3/e4, review 031/045/046/058) and `AGENTS.md`; also `flake.nix` gained two commented-out dev-tools lines (`# shellcheck`, `# python314`) after 6be44b76, not the seat's. Never touch or commit any of them. No SL-013 jj workspace exists; other workspaces (`.worktrees/backlog-wins`, `nanoid`, `render-proto`) are separate trees but share the fasl cache.

## Autonomy log
- PHASE-01 | t/fixtures/pointer.lisp takes buttons as Linux evdev codes (`+button-left+` #x110, right, middle), not designators; PHASE-02's `*buttons*` table may absorb them | test-fixture shape, scope kept | decided
- PHASE-01 | t/headless.lisp: `gesture-arguments` gains a `(:sleep ms)` step and `wtype-command` is lifted out, so `gesture` and the held keyboard share one wtype command line | adjacent refactor, DRY | decided
- PHASE-01 | F-5 negative controls ran in the loaded image (adapter / observer method redefined to a no-op), not a scratch copy | the redefinition is what the harness ran: each control went red for its own reason | decided
- PHASE-01 | record-delta as a range e478071^..ed376c41 (EN-2 flake commit + code) — sweeps doctrine-only commits f206c4a, 66df9c6 (SL-011), 80230f8 (ISS-015), no foreign source; `--commit` alone left VT-3 (flake.nix) unattributable | decided
- PHASE-02 | t/fixtures/pointer.lisp drops its evdev constants; pointer-press/pointer-release/drag take a button designator and read the code from `*buttons*` (`button-code-of`) | one table (carry from C1) | decided
- PHASE-02 | EX-3's "two places" that rebuild a key with extra modifiers: only `keymap-with-cancel-keys` exists; it alone uses `designator-with-modifiers` | plan text stale, scope kept | decided
- PHASE-02 | `designator-parts` (generic, internal) and `button-name` added in src/model/keys.lisp so `key-string` keeps one modifier loop; a model-level type dispatch for printing, not binding-object dispatch (EX-4 holds) | realisation choice, variance row for audit | decided
- PHASE-02 | `button-name` prints a code outside `*buttons*` as ButtonN (not read back; documented) so print-object never errors | realisation choice | decided
- PHASE-02 | `*press*` exported from orrery.wm beside `*seat*` (test hook; PHASE-06 drag commands read it) | design names the special, not its export | decided
- PHASE-02 | orrery.asd: integration `bindings` now depends on `fixtures/pointer` (moved after `pointer-headless`) so t/bindings.lisp sees `with-held-modifiers` | EX-8 load order | decided
- PHASE-02 | mode-local-button's final "press no longer fires" check cannot fail at root (empty root keymap); the destroy assertion is `seat-binding` NIL; the compositor-side witness is PHASE-03/EX-6 as planned | pi review F1, accepted | decided
- PHASE-02 | record-delta: completion auto-recorded a span sweeping f898cbb, 6ac7d0a (SL-011 audit); narrowed with `--commit 6e8a4700 --force` | decided
- PHASE-03 | `leave-mode :commit` forgets the sent focus whether or not a switch was pending (any committing on-release mode resends focus) | design table names "switcher commit (`leave-mode :commit`)"; EX-2 wording; simplest reading | decided (variance row for audit)
- PHASE-03 | `click-focus` kept in src/wm/seat.lisp beside `take-focus` (VT-1); pi had put it in mode.lisp claiming a forward reference would cost lint; moved back, lint 0 warnings | design location | decided
- PHASE-03 | `focus-sent` moved from t/layer-shell.lisp to t/fixtures/requests.lisp (with `*focus-requests*`), now shared by t/seat.lisp and t/commands.lisp | STD-003 | decided
- PHASE-03 | Sonnet's fixture `named-windows` clashed with t/arrangement.lisp's `named-windows` when both suites load (style-independence: 13 tests, invalid number of arguments); renamed `windows-by-name` | fixture name | decided
- PHASE-03 | no existing focus test changed under `take-focus` (no drift) | risk cell check | decided
- PHASE-03 | the EX-6 control run in a scratch copy (rsync, sources touched, `asdf:system-source-directory` printed to prove the copy loaded) | SL-011 lesson | decided
- PHASE-03 | click tests bind `*rules*` to `(share-h)` (perturb `rules` row failed: STD-001); fix squashed into the phase commit (fe0a3677 → 632b9672), delta re-recorded with `--commit 632b9672 --force` | one code commit per phase | decided
- ISS-016 | `held-modifiers-surround-the-body` sets its own root (enters an on-release Super keymap via `with-test-switcher`) and awaits the watch; perturb keymap-root FAIL before, pass after; commit 5a96bc77; ISS-016 resolved fixed; ISS-007 resolved fixed citing 632b9672 | seat ruling: this slice's own STD-001 breach | decided
- PHASE-04 | `hit-tile` overlap: the plan history's head wins only when its tile holds the point, else the earliest hit in plan order (design silent when the head is not among the hits) | simplest reading of design § The hit test | decided
- PHASE-04 | container-entry `content` is the exact (unrounded) rule tile without a reserve, beside the rounded `rect` (design: `(or content rect)`); PHASE-05 reads it as the resize extent | design text kept; pi review F1 accepted | decided
- PHASE-04 | `plan-tiles` returns `(window rect visible-p)` per window entry; `rect-holds-point-p` lives in src/model/geometry.lisp | realisation choice (variance row for audit) | decided
- PHASE-04 | `render` records `rendered-cell` after the window operations are sent, so a render that fails mid-way records nothing | pi review F9 | decided
- PHASE-05 | t/drag.lisp `an-edge-extent-is-the-owner-s-content-not-the-rect`: Sonnet's no-reserve point (550, 300) is nearer b's right edge (tile 333-667); moved to (450, 300) so it still pins :left | hand-computed test value wrong, pi reported it without editing | decided
- PHASE-05 | `resize-edges` drops an edge whose owner's content extent is not positive (`edge-fraction` would divide by zero); it does not try the opposite edge | design silent; pi review F2 | decided (variance row for audit)
- PHASE-05 | `drag-live-p` compares area, history and style through `plan-current-p`; `plan-container-entry` (src/model/plan.lisp) replaces the hand-rolled lookups in chrome `active-window` and drag; `opposite-side` lives in src/model/side.lisp | pi review F1, F4, F5; DRY | decided
- PHASE-05 | verify-vt VT-3 FAIL: `drag-live-p` is reached one helper away (`drag-live-under` in t/fixtures/drags.lisp), not named in t/drag.lisp | keyword variance for audit (seat rule: never add a keyword) | decided
- PHASE-06 | drag-resize socket call does nothing (start guard 1, `*press*` NIL); refuse instead? — for audit (variance C-17) | user ruling: keep the guard | decided
- PHASE-06 | `tree-equal-p` added in src/model/tree.lisp (ids not compared) to decide "differs from drag-last-tree"; no tree value equality existed | variance C-65 | decided
- PHASE-06 | `drag-finish` ends a running drag without a liveness check; the check arrives with the swap drop (PHASE-07) | EX-4 wording, resize unaffected; variance C-150 | decided
- PHASE-06 | `mark-seat-removed` clears the drag slot (adapter-direct, before the drain), so no op_end can reach a removed seat | EX-1, variance C-158 | decided
- PHASE-06 | `start-drag` kinds through `ecase` (only :resize now); `drag-start-site` returns values | Opus review F6, F9 | decided
- PHASE-06 | quick click: river may never send op_release if the button is released before the press sequence's manage_finish → stuck grab (Opus review F1, river source) | fix would contradict DEC-010; RSK-012 | escalated
- PHASE-06 | no `wm-stopping` start guard (river ends the op at stop: handleDestroy → opEndPointer); a failed op_start_pointer send leaves the slot set until liveness breaks (state-before-request, as send-focus) | Opus review F7, F8 accepted | decided
- PHASE-09 | `release-drag-at` split out of the `drag` fixture (t/fixtures/pointer.lisp): the one-flush last motion + release + frame lives once, `drag` calls it; the gesture awaits the waypoint's delta before the final batch | fixture, DRY; EX-3 of PHASE-01 kept | decided
- PHASE-09 | grab 10 px inside the left tile's right edge; "divider ends at about x2" checked as first divider + (x2 − x0) within 12 px (equals x2 + 10) | design wording, edge follows the pointer | decided
- PHASE-09 | test binds `*hold-milliseconds*` 8000 for two drags in one hold | test binding (C1 carry) | decided
- PHASE-09 | F-6 mutations run in scratch copies (rsync, sources touched, `asdf:system-source-directory` printed = the copy) | SL-011 lesson | decided
- PHASE-09 | verify-vt VT-1 FAIL: keyword `pointer-position` absent from t/drag-headless.lisp; the position assumption is witnessed by the drag's `drag-start` equalling the press point, not by naming the slot | keyword variance for audit (never add a keyword) | decided
- PHASE-09 | RSK-012 measured (throwaway, not committed): one-flush press + release → op_release arrives, slot NIL, next drag starts; stuck grab not reproduced; facts appended to RSK-012 | seat request, evidence only | decided
- PHASE-07 | drag-swap socket call does nothing (start guard 1, `*press*` NIL); refuse instead? — for audit (variance C-98) | user ruling: keep the guard | decided
- PHASE-07 | `rect-outline` omits strips with no area and keys the stroke-0 fill `:top`; `:hollow-only` tests the rect inset by the requested width (selection rule unchanged) | design silent on zero-area strips; a zero-sized buffer must not reach river; variance C-175 | decided
- PHASE-07 | `desired-chrome`'s drag is `&optional`, so no existing chrome test changed (no drift) | EX-5, risk cell | decided
- PHASE-07 | `drag-target` (model) shared by `swap-outlines` and the drop; `same-tiles-p` in plan.lisp; `running-swap-drag`, `swap-key` added | DRY; variances C-70, C-29 | decided
- PHASE-07 | drop: whole liveness first, then `fresh-plan` once for the tiles (Opus N1); `drag-live-in-p` keeps its two-argument shape, tiles against the stored plan | Opus review | decided
- PHASE-07 | Opus N2 (one walk instead of three replants is shorter) not taken: DEC-124's amendment names the three replants; for whoever owns DEC-124 | design authority | decided
- PHASE-07 | verify-vt VT-7 FAIL: keyword `tree-swap-items` absent from t/drag-session.lisp; the drop tests assert the swapped tree literally | keyword variance for audit (never add a keyword) | decided
- PHASE-08 | `reconcile-cursor-themes` lives in src/wm/bindings.lisp right after `reconcile-xkb-seats` (design: "beside"); `*xcursor-theme-since*` (2) in src/wm/wm.lisp beside `*exit-session-since*`. In wm.lisp it breaks POL-001: wm.lisp loads before seat.lisp's defstruct, so the seat accessors cannot inline (2 style warnings) | realisation choice; variance row for audit | decided
- PHASE-08 | verify-vt VT-2 FAIL: keyword `set-xcursor-theme` absent from src/wm/wm.lisp (it is in bindings.lisp; wm.lisp has the `reconcile-cursor-themes` call in manage) | keyword variance for audit (never add a keyword) | decided
- PHASE-08 | `spawn-environment (display)` (src/session/session.lisp, exported from orrery.session) is the pure env list `spawn` passes to `env`; spawn's shape unchanged | testability, adjacent refactor | decided
- PHASE-08 | `*cursor-theme*` re-exported from the facade `orrery` beside `*style*` (a user value; t/layers.lisp follows) | design silent on the facade | decided
- PHASE-08 | `manage-sent` (t/fixtures/requests.lisp) runs manage with the theme only when every seat's proxy is a `versioned-proxy` (`theme-manage-runs-with`), else NIL; the two exit-session manage helpers in t/commands.lisp bind it NIL: hand-built seats hold keyword proxies that answer no VERSION (STD-001; perturb cursor-theme row green) | fixture | decided
- PHASE-08 | no unit test reads the shipped root keymap for the three bindings (STD-001; keymap-root row); EX-3's "no clash" holds structurally: the switcher's Super+Shift+Tab is in its mode keymap, which shadows root only inside the mode; checked live at VH-1 | criteria reading | decided

## PHASE-01 run (C1, 2026-12-06)

Commit: code ed376c41 (`feat(SL-012): virtual pointer, held keyboard and seat pointer-position`). A foreign commit (80230f8a, ISS-015 backlog) landed between the preflight commit and this one.

VA-1 (RV-051 F-5), both on the host:
- Clean shell: `direnv exec .` with `XDG_DATA_DIRS` and `XDG_DATA_HOME` set to an empty directory and `XDG_CACHE_HOME` a fresh empty fasl cache; `WAYLAND_PROTOCOL_DIRS`' last entry is the pinned `wlr-protocols-0-unstable-2022-09-05/share/wlr-protocols`. Loading `orrery/integration` generated `vendor/cl-wayland-client/generated/unstable/wlr-virtual-pointer-unstable-v1` into the empty cache; `pointer-headless` suite: 19 checks, 19 pass.
- Headless run (normal shell): layout extent (1280 . 720); after `pointer-move-to 123 321` and a left press/release over the single foot window, the observer recorded one window_interaction, for that window's proxy, and the seat's `pointer-position` was (123 . 321); a second move to (700 . 50) and press gave (700 . 50). River also sends the seat's starting position (100 . 100) before any motion.
- Negative controls (in-image): adapter a no-op → "the seat never learned the pointer position"; window_interaction observer a no-op → "river reported no interaction with the window". Each run: 5 checks, 2 fail (the second failure is "BODY outlived the hold": `is-eventually` waits 10 s, the hold is 3 s).
- Unit red first: `river-seat-pointer-position-only-posts` failed with UNDEFINED-FUNCTION SEAT-POINTER-POSITION (4389 checks, 1 fail) before the code.
- Fixture read: `drag`'s final motion, release and frame are three queued requests then one `wl-display-flush` in `pointer-queue` (EX-3).

VA-2, host gate after the phase: `just test` 4392 / 0; `just lint` 0 warnings (first run); `just integration` 798 / 0 (baseline 779 + 19); `just style-independence` pass.

Workers: Sonnet ×2 (phase sheet + 23 ledger quotes; contract tests t/seat.lisp + t/pointer-headless.lisp). pi `implement` ×3 on one session (code: ceiling at 60 requests before writing the fixture, continued; refactor): about $0.09 in all. pi miss: spent its first run's budget exploring generated files before writing the fixture.

Carry to PHASE-02+: bodies of `with-held-modifiers` must end inside `*hold-milliseconds*` (3000); gesture tests with several waypoints should bind it. A failing `is-eventually` inside a hold also reports "BODY outlived the hold".

## PHASE-02 run (C2, 2026-12-06)

Commit: code 6e8a4700 (`feat(SL-012): pointer buttons in keymaps`). Foreign commits f898cbb (SL-011 source fix: session/control, justfile) and 6ac7d0a landed before it; no file overlap.

Red first (Sonnet tests, before code): `just test` 4414 checks, 18 fail, all new tests (undefined MAKE-BUTTON / BUTTON-P / DESIGNATOR-WITH-MODIFIERS, `invalid-key` "unknown keysym MouseLeft", `*press*` unbound); the Mouse9 control passed as intended. `just integration` 801, 2 fail (asd load order; "MouseMiddle" invalid-key).

VA-1, host gate after the phase: `just test` 4465 / 0; `just lint` 0 warnings (first run); `just integration` 818 / 0 (798 + 20); `just style-independence` pass. `verify-vt 12`: PHASE-02 VT-1..VT-8 PASS.

pi `judgement` review (10 findings): fixed F2 (`*press*` export), F4 (ButtonN documented), F7 (stale comments); accepted F1 (see Autonomy log), F5 (mirrors `bind-creates-binding-object`), F6 (`reconcile-bindings` over buttons is covered by the headless lifecycle test), F8 (logged variance), F9, F10 (fixture convenience); rejected F3 (the test spells the table on purpose: EX-1 is the contract).

Workers: Sonnet ×2 (sheet + 36 ledger quotes, staleness not stale; contract tests). pi `implement` ×1 session (ceiling at 60 requests after the edits landed, one continuation to report) ≈ $0.09; pi `judgement` ≈ $0.05. pi miss: none in code; the parse-key docstring it wrote was garbled ("a keysym's name or its LNX alias"), fixed by the orchestrator.

## PHASE-03 run (C2, 2026-12-06)

Commit: code 632b9672 (`feat(SL-012): click focus and take-focus`; first committed as fe0a3677, the `*rules*` test fix squashed in). Sheet drafted by the sub-orchestrator.

Red first (Sonnet tests, before code): `just test` 4488 checks, 13 fail (undefined TAKE-FOCUS / CLICK-FOCUS; focus_window not sent for focus-last, directional, tree-order and the two committing leave-mode tests; adapter posted nothing). `just integration` 831, 4 fail from 2 tests (click and mode-local witness: focus did not move; river did report window_interaction).

VA-1 (EX-6 negative control): scratch copy with `destroy-binding-object` for `river-pointer-binding-v1` returning OBJECT, no destroy request; loaded from the copy (system-source-directory confirmed). `mode-local-button`: 14 checks, 3 fail — "river reported no window_interaction", "the press after the mode was eaten: focus is …", "BODY outlived the hold". `seat-binding` NIL still passed there (the table forgets it), so only the compositor-side witness catches the leak. Same copy, `clicking-an-unfocused-window-focuses-it`: 5 / 5 pass. Restored build (the real tree): `just integration` 829 / 0.

VA-2, host gate: `just test` 4498 / 0; `just lint` 0 warnings; `just integration` 829 / 0; `just style-independence` pass (after the `windows-by-name` rename; it failed first with 13 tests). `verify-vt 12`: PHASE-03 VT-1..VT-5 PASS. Caller list read against design § Target behaviour: focus / focus-in-tree-order / focus-last → take-focus; leave-mode :commit → forget-sent-focus; passive callers unchanged.

Workers: Sonnet ×2 (contract tests; ledger variance rows for PHASE-02/03). pi `implement` ×1 (30 requests, ≈ $0.03). pi miss: placed `click-focus` in mode.lisp on a false lint claim. Sonnet miss: a test named "...leaves-the-mode" that asserts the mode is kept (renamed `...keeps-the-mode`); the fixture name clash above.

`just perturb` (all rows) first failed `rules` (both new click tests read the shipped `*rules*`: under reversed rules the windows overlap; STD-001) and `keymap-root` (ISS-016 only). The click tests now set `*rules*` to `(share-h)` through `with-saved-values`; `just perturb rules` pass, `just integration` 829 / 0, lint 0. ISS-016 (SL-011 close) reports the PHASE-01 test `held-modifiers-surround-the-body` fails the keymap-root row: open, SL-012's to fix before close (POL-002).


## PHASE-04 run (C3, 2026-12-06)

Commit: code c668dad4 (`feat(SL-012): plan inputs, currency and the hit test`). ISS-016 fix before it: 5a96bc77.

Red first (Sonnet tests, before code): `just test` did not compile (`:HISTORY is not a known argument keyword` in `tiled-plan`): the whole suite red at load. 43 new checks.

VA-1, host gate: `just test` 4549 / 0; `just lint` 0 warnings; `just integration` 830 / 0; `just perturb` 14 / 14 rows pass. `verify-vt 12`: PHASE-04 VT-1..3 PASS (after record-delta `--commit c668dad4 --force`).

pi `judgement` review (9 findings): fixed F3 (writers test covers the three new readers), F4 (currency fails for x, y, width, height and for history tails), F8 (point test moved to geometry), F9 (render records after the operations); accepted F1 (unrounded content, design text), F6 (weak alone, the reserve test discriminates), F5 (a plan knows no client size: the tile is the placement by construction); deferred to PHASE-06 F2 (`plan-from-literal` / `is-plan` carry no area, history or content: a grab test built from a literal plan can never be current) and F7 (`hit-tile` on a NIL point: the grab must guard a seat with no pointer position).

Workers: Sonnet ×2 (sheets + ledger quotes for PHASE-04 and PHASE-05, not stale, 20 + 40 quotes; contract tests). pi `implement` ×1 (23 requests, ≈ $0.03), pi `judgement` ×1. pi miss: none.

## PHASE-05 run (C3, 2026-12-06)

Commit: code 8d83f3c6 (`feat(SL-012): the pure drag value and resize edits`).

Red first (Sonnet tests, before code): `just test` 4579 checks, 27 fail, all undefined drag functions; the fixture self-check passed.

VA, host gate: `just test` 4642 / 0; `just lint` 0 warnings (layer check: src/model/drag.lisp names no WM or session symbol); `just integration` 830 / 0; `just perturb` 14 / 14. `verify-vt 12`: PHASE-05 VT-1, VT-2 PASS; VT-3 keyword variance (see Autonomy log). record-delta `--commit 8d83f3c6 --force`.

pi `judgement` review (6 findings): confirmed DEC-028 (tree-move-edge, climb-answer, handlers, `*minimum-share*` untouched; resize-tree from the plan's tree with the total delta), layer clean, reserve arithmetic right. Fixed F1 (`plan-current-p` in `drag-live-p`), F3 (the focus-history resize test now asserts the grab picked an edge), F4 (`plan-container-entry`), F5 (`opposite-side`); accepted F2 (zero-extent guard, variance); declined F6 (a slot-preservation test for `drag-updated`; EX-1 fixes the slots).

Workers: Sonnet ×1 (contract tests). pi `implement` ×1 (≈ $0.04; one refused start: 70 requests is above the policy maximum 60), pi `judgement` ×1. pi miss: none; it caught a wrong hand-computed test value and reported it rather than editing the test.

Carry to PHASE-06: `plan-from-literal` / `is-plan` carry no area, history or content, so a WM test built from a literal plan can never pass `plan-current-p` (extend the literal or evaluate); the grab must guard a seat with no `pointer-position` before `hit-tile` (`rect-holds-point-p` destructures the point).

## PHASE-06 run (C4, 2026-12-06)

Commit: code 370221c1 (`feat(SL-012): the drag session over manage and drag-resize`). Sheet, ledger staleness (not stale; 61 governing quotes) and contract tests by Sonnet; API pinned by the sub-orchestrator in `.doctrine/state/slice/012/phase-06-spec.md`.

Red first (Sonnet tests, before code): `just test` 4670 checks, 22 fail, all new drag-session tests, each an undefined function (SEAT-DRAG, WM-LOCKED-P, DRAG-STEP, ...).

Negative controls (in the loaded image, drag-session suite, 73 checks; baseline 0 fail): start ignores `:ending` 3 fail; `:ending` cleared after the drain 7; no `settle-drags` 6; a step that always writes 1; `drag-step` without its own liveness check 1; removal keeps the slot 1.

VA-2, host gate: `just test` 4715 / 0; `just lint` 0 warnings; `just integration` 830 / 0; `just perturb` 14 / 14; `just style-independence` pass. `verify-vt 12`: PHASE-06 VT-1, VT-2, VT-4 PASS. record-delta `--commit 370221c1 --force`.

Opus review (user ruling; reason: manage-sequence request order and the `:ending` machine): no blocker in code; verified against river's source that op_delta precedes binding presses, a locked manageFinish keeps the held op_end, and stop ends any op. F1 (quick-click stuck grab) escalated, RSK-012. F2 (removal test did not pin "no op_end": reap drops the seat before settle) and F3 (drag-step's own liveness untested) fixed with tests; F4 (settle after the manage-time writers) fixed with an adoption-mid-drag test; F5 docstring; F6 ecase; F9 values; F7, F8 accepted.

Workers: Sonnet ×1 (sheet + ledger quotes + 22 contract tests), Opus ×1 (review). pi `implement` ×1 (61 requests, ceiling after the code landed; ≈ $0.09). pi miss: none in code; spent its last request rewriting drag.lisp through its private /tmp (no effect). Orchestrator simplified `drag-resize` (`current-seat` guard dropped: guard 1 fails first).

Carry to PHASE-09: RSK-012 suggests a press-and-release-in-one-flush headless case; the gesture relies on `op_delta`'s total being written through `drag-step` per sequence. Carry to PHASE-07: `start-drag`'s `ecase` gains `:swap` (no edges: the start condition is the hit window); `drag-finish` gains the liveness check and drop before `end-drag`; `drag-step` already moves the point for every kind.

## PHASE-09 run (C5, 2026-12-07)

Commit: code bb7ab50c (`test(SL-012): headless resize gesture with the release-batch witness (PHASE-09)`). Spec pinned by the sub-orchestrator (`.doctrine/state/slice/012/phase-09-spec.md`); sheet, ledger staleness (not stale; C-35, C-54, C-55, C-105, C-107, C-140, C-141, C-144, C-187, C-R6 quoted) and the test by Sonnet; observer extension by pi.

Fixture read (EN): `drag`'s last motion, release and frame still go out in one `pointer-queue` (one `wl-display-flush`), now in `release-drag-at`, which `drag` calls.

Gesture (EX-1) against the real code: `drag-headless` 18 / 18 pass. Observed: the release sequence holds `(op_delta x2−x0 0)` and `op_release`; no earlier sequence holds that delta; slot NIL after; divider 640 → 490; second drag from divider + 10 to + 100 gives `(op_delta 100 0)` in its release sequence and the divider follows.

VA-1 (RV-051 F-6), each in its own scratch copy, loaded path printed and equal to the copy; each diff read: it is the named candidate.
1. WM acts on the previous delta (the `river-seat-v1-op-delta` adapter steps by the delta before the current one, so the release sequence's delta is never applied): 19 checks, 8 fail. First failures: "the divider is at 790, not near 490" and "the divider stopped at the waypoint's, 790" (x1's position); the rest cascade (second drag never started; hold outlived).
2. Second drag measured from the first drag's origin (`drag-step-live` adds this drag's start x − the first drag's start x): 19 checks, 2 fail: "the divider is at 460, not near 590" (off by x0* − x0 = −130) and "BODY outlived the hold" (the failing `is-eventually` waited past the hold; C1 noted this secondary). First drag unaffected.
3. Gesture body outlives the hold (test body ends with `(wait-for #'hold-ended-p)`): 19 checks, 1 fail: "BODY outlived the hold."
Restored (the real tree, which the copies never changed): `drag-headless` 18 / 18, and the full integration run below.

VA-2, host gate: `just test` 4715 / 0; `just lint` 0 warnings (first run); `just integration` 848 / 0 (830 + 18); `just perturb` 14 / 14 rows pass. `verify-vt 12`: PHASE-09 VT-1 FAIL, keyword variance (see Autonomy log). record-delta `--commit bb7ab50c --force`.

RSK-012 measurement (seat request; host; throwaway test in a scratch copy, not committed): pointer 10 px inside the left tile's right edge, pointer-position awaited, then press + release + frame in ONE flush with Super held and `Super+MouseRight` → `drag-resize`. Three runs, the same: one sequence carried `(op_delta 0 0)` and `op_release` (river had started the op; the release was handled in `.op` mode); the slot was NIL once quiet and after one more sequence; divider unchanged (640); a following drag started from its own start, got `op_delta −100 0` + `op_release`, moved the divider 640 → 540 and cleared the slot. Stuck grab not reproduced by one client flush; the risk's window (manage_finish after river processed the release: orrery slow) is not forced by this and was not measured. Appended to RSK-012.

Workers: Sonnet ×1 (reason: ledger quote transcription and a contract test from EX-1; sheet + 10 quotes + test, compiled first time, 18 / 18). pi `implement` ×1 (observer extension, 18 requests, ≈ $0.01). pi miss: none. Sonnet miss: none.

Carry to PHASE-07: the swap gesture (EX-8) reuses `resize-gesture`'s shape — generalise it over the button and its awaited delta (it lives in t/drag-headless.lisp) rather than copy it; `release-run` / `check-release-delta` already serve "the decisive delta first appears in the op_release sequence"; the observer records no seat proxy (one seat headless).
- Seat · RSK-012 · user ruling (2026-12-07): accept the risk for SL-012; DEC-010 unchanged; RSK-012 stays open with C5's measurement; revisit if a stuck grab is seen at PHASE-08 VH-1 · escalated → ruled

## PHASE-07 run (C6, 2026-12-07)

Commit: code c6ebf11b (`feat(SL-012): drag swap, swap outlines and swap-last (PHASE-07)`). API pinned by the sub-orchestrator (`.doctrine/state/slice/012/phase-07-spec.md`); sheet, ledger staleness (not stale; 45 governing quotes) and contract tests by Sonnet; code by pi.

Red first (Sonnet tests, before code): `just test` 4751 checks, 31 fail, all new (undefined TREE-SWAP-ITEMS, RECT-OUTLINE, SWAP-OUTLINES, DRAG-SWAP, SWAP-LAST; `desired-chrome` arity). Headless EX-8 compiled only before the code. Sonnet also ran its mutations against a throwaway reference implementation (not the tree): no tiles check, drop ignoring closed-p, primary-seat-only outlines, stored plan for fresh-plan, no liveness, target = grabbed: each caught by its named test.

Opus review (user ruling; reason: three replants over lineages sharing containers): no blocker; probes of deep shared lineages, a container against a window in its ancestor's sibling, ids (kept, nothing minted), normalise (unchanged), sharing (off-lineage subtrees EQ), placeholder collision (fresh cons) all sound; drop ordering in manage sound. S1 (`same-tiles-p` untested: a rects-only mutation passed the suite) and S2 (drop not pinned to the whole liveness check) fixed with tests by pi; N1 applied; N2 declined (see Autonomy log). The S2 test first drove the step in the release's batch, so `drag-step` ended the drag before the drop's own check; reworked so the drag reaches b in one sequence and a delta-free release meets the break. Control (src edited, restored): drop without `drag-live-in-p` → 2 fail ("a locked WM: the drop swapped", "a tree edited, moving no tile: the drop swapped"); restored 4806 / 0.

VA-1, host gate: `just test` 4806 / 0; `just lint` 0 warnings (first run); `just integration` 864 / 0 (848 + 16; EX-8 swap gesture green); `just perturb` 14 / 14. No existing chrome test edited. `verify-vt 12`: PHASE-07 VT-1..6, VT-8 PASS; VT-7 keyword variance. record-delta `--commit c6ebf11b --force`.

Workers: Sonnet ×1 (reason: ledger quotes and contract tests transcribed from criteria; sheet + 45 quotes + 31 failing tests + fixture generalisations: `press-work`/`grab-sent` over the command, `drag-gesture` over button and delta). Opus ×1 (review, user ruling). pi `implement` ×2 (code: 61 requests, ceiling after the report, ≈ $0.11; review tests: 31 requests, ≈ $0.06). pi miss: none in code; orchestrator folded `rect-outline`'s two item builders into one. Sonnet miss: none.

Carry to PHASE-08: root bindings `Super+MouseLeft` → `drag-swap`, `Super+Shift+Tab` → `swap-last` are PHASE-08's (not added); `drag-swap`/`swap-last` are exported from orrery.commands only (like `drag-resize`, not the facade).

## PHASE-08 run (C7, 2026-12-07)

Commit: code d9b013df (`feat(SL-012): cursor theme and the default pointer bindings (PHASE-08)`); parent 1204d3af is a foreign SL-014 doctrine commit. Spec pinned by the sub-orchestrator (`.doctrine/state/slice/012/phase-08-spec.md`); sheet by the sub-orchestrator (ledger not stale: design.md unchanged since the rows were written); tests and code by pi.

Red first (pi tests, before code): `just test` 4821 checks, 14 fail, all in the 7 new tests (undefined RECONCILE-CURSOR-THEMES, SEAT-SENT-CURSOR-THEME, SPAWN-ENVIRONMENT).

VA-1, host gate: `just test` 4826 / 0; `just lint` 0 warnings (twice; a first placement in wm.lisp gave 2 style warnings, moved to bindings.lisp); `just integration` 864 / 0; `just style-independence` pass; `just perturb` 15 / 15 rows pass (new `cursor-theme` row: both suites green with ("Adwaita" . 32), integration against real river included). `verify-vt 12`: PHASE-08 VT-1, 3..7 PASS; VT-2 keyword variance (see Autonomy log). record-delta `PHASE-08 --commit d9b013df --force`.

Workers: pi `implement` ×2 on one session (tests: 44 requests, ≈ $0.07; code: ceiling at 56 requests after the edits and the perturbed unit run landed, not continued, ≈ $0.09). pi miss: put `reconcile-cursor-themes` in seat.lisp and `*xcursor-theme-since*` in wm.lisp (spec said wm.lisp; the spec was wrong on load order); spent its last requests on an unrelated `lookup` search.

### For reconcile (EX-7)

- **DEC-011** (default root keymap): the root keymap in src/commands/commands.lisp now has **52 bindings** (49 before SL-012; counted from the `*root-keymap*` defkeymap at d9b013df). SL-012 adds Super+MouseLeft → drag-swap, Super+MouseRight → drag-resize, Super+Shift+Tab → swap-last (DEC-125). Super+Shift+Tab is provisional until VH-1's verdict (fallbacks Super+Alt+Tab, Super+Shift+grave).
- **DEC-017** (pointer resize deferred): amend: tiled pointer resize is built in SL-012 (Super+right-drag, `drag-resize`); the edge-move definition and the minimum share stand.
- **PRD-001 §6**: reconcile at /reconcile (design § Code impact: "PRD-001 §6 is reconciled at `/reconcile`"): pointer input — click focus, drag resize, drag swap, swap-last, cursor theme — is now built.
- **DEC-120**: becomes one drag at a time in the WM (not per seat).
- **DEC-122**: the swap outline width is a placeholder of its own (outline colours stay placeholders).
- **DEC-124**: the swap is `tree-swap-items` over any item, three `replant`s through a placeholder, not two (amended in DEC-124's record 2026-12-06 from RFC-002 / IMP-076; confirm the record). Also for DEC-124's owner: PHASE-07 Opus N2 (one walk would be shorter than three replants), declined in the run.
- **DEC-127** and **DEC-133**: add the focus history to the inputs a drag and a plan compare (`plan-current-p`).
- From the Autonomy log, for audit rather than reconcile but listed so nothing is lost: variance rows C-17 and C-98 (a control-socket call to `drag-resize` / `drag-swap` does nothing; refuse instead?); RSK-012 (quick-click stuck grab; accepted for SL-012 by the user, revisit if seen at VH-1); verify-vt keyword variances PHASE-05 VT-3, PHASE-09 VT-1, PHASE-07 VT-7, PHASE-08 VT-2; ISS-007 and ISS-016 resolved.

### VH-1: pending, the human's

No agent can pass it. Steps, in a nested or the real session running this commit (d9b013df or later):
1. Restart orrery on this build (`just promote` then restart, as for SL-011, or a nested river).
2. Click an unfocused window: it takes keyboard focus.
3. Hold Super, right-drag near a divider: the edge (or edges, near a corner) follow the pointer live; release ends the drag.
4. Hold Super, left-drag a window over another: both outlines show while dragging; on release the two windows swap; release over the same window or empty space changes nothing.
5. Focus window A, then B; press Super+Shift+Tab: B swaps with A. Inside the switcher (Super+Tab held), Super+Shift+Tab still steps back through the list (no clash).
6. Verdict on Super+Shift+Tab: keep, or move to Super+Alt+Tab / Super+Shift+grave (EX-3: the binding moves in PHASE-08 if so).
7. Watch for a stuck grab after a quick Super+click (RSK-012).
Record "VH-1 passed/failed, date, what was seen, Super+Shift+Tab verdict" under this section.

- **VH-1 passed** (2026-12-07; recorded by the seat on the user's report, verbatim "pass." in reply to steps 1–7). Super+Shift+Tab verdict: keep (no move requested); DEC-011's count of 52 and DEC-125's binding stand, no longer provisional. No stuck grab reported (RSK-012 stays open, accepted for this slice).


VA-2 (Sonnet, reason: close reading against criteria; 2026-12-07): PASS — every EX-7 item listed and accurate against design § Governing rules and § Code impact; root binding count independently 52. Ledger: variance rows C-78, C-93, C-79, C-77 (phase PHASE-08) by the same spawn.

PHASE-08 flipped `completed` with **VH-1 pending (the human's)**, as SL-010 PHASE-07 and SL-011 PHASE-08 did.

### PHASE-08 VH-1 — passed (user, 2026-12-07)

Recorded by the SL-013 seat (the default workspace was busy with another orchestration). Live, after `just promote main` (SL-012 + SL-013): click focuses its window; Super+right-drag resizes live; Super+left-drag shows both outlines and swaps on release; Super+Shift+Tab swaps with the last window. User's words: "all VH pass". Super+Shift+Tab verdict: **keep** — the user passed it and asked for no move (EX-3's provisional binding stands). Also: Super+drag on a fullscreen or maximised window does nothing; QUE-009 answered with that.
