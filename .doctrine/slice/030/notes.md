# Notes SL-030: A pad slot: a second overlay context, sent to and summoned over the current context

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## The forward queue

This slice is the last of the three pieces settled on 2026-12-11, so its notes
carry what comes after it and what each later item inherits. The order here is
a queue, not a ranking (`RFC-003` §3.1 rules the same way).

| next | inherits from SL-029/030 | home |
|---|---|---|
| **SL-032** — persist the shown pad | Cut from this slice 2026-12-14 (DEC-285). Inherits `wm-current-pad` / `wm-pad-shown-p` (inq-2), DEC-283's summon focus, and restore that already keeps every `:pad`. | the next slice, `needs` SL-030 |
| **IMP-127** — each tier has a bindable visibility toggle | Carries the flag this slice leaves always true. Wants `PLACEMENT-VISIBLE-P`'s third outcome ("present but not shown"), one settable and persisted flag per tier, focus fallback when the focused tier is hidden, and the query the control socket needs (`IMP-081`, `IMP-083`). The user's ask of 2026-12-11: a hotkey each for own floats, pins and the pad. | its own slice, third in the chain |
| **IMP-129** — setters, not toggles | The API shape for what IMP-127 binds; designed after the config prototype has been used for real. | backlog |
| **IMP-128** — zoom above the tiers | Zoom stays as SL-029 left it (DEC-271): a maximised window hides only the other windows of its own tier (`show-zoom` applies to one tier's plan); fullscreen covers every tier above it, the pad and its dim included. IMP-128 is what zoom *above* the tiers would add. (Corrected 2026-12-14: this row said a maximised window hides the pin and the pad, which DEC-271 reversed.) | backlog |
| **QUE-016** remainder | DEC-254 answered "shown together". Still open: how a pad's floats and the current context's are told apart beyond stacking, and what a float command that names no window means when two groups are shown. | knowledge record |
| **IMP-033** — window rules | Sending an app to a pad by app-id/title. The rule machinery also decides which pad a *new* window joins, which is the admission-target question IDE-015 raises. | backlog |
| **IMP-004** — multiple outputs | RFC-003 §2.8's a/b/c (slot on the seat, keyed by output, or on the seat recording its output; lean c). Parked until a second output is laid out. | backlog |
| **IMP-093** — floating containers | A pad holding a group, which IDE-015 wants for its per-app pads. Until it lands a pad holds single windows. | backlog |
| **IDE-024** — tiled composition | Unrelated to pads; shares the context entity and DEC-252's storage split. | idea |
| **IMP-122** — the stop shape | DEC-255 settled the outcome; the stop's shape lands with the implementation. `unpin` reads it. | backlog, `next` |
| **Promotion** | `pin`, `unpin`, `send-to-pad`, `show-pad` and the pad definitions live in `~/.config/orrery/init.lisp` (PRD-003). If they prove out, promoting them into `src/` is a separate item, and each `orrery::` reach in the config marks a missing extension point (DEC-223). | backlog, when it happens |

## Design triage (2026-12-14)

Run `dr-01a271d0`, exploring. Concerns are the run's `inq-` nodes; this is the
map, not the answers.

- **Open questions** — pad identity (inq-1), the shown-pad state and its name
  (inq-2), visibility by omission at `shown-cells` (inq-3), removal vs
  `visible-p` for covered entries (inq-4), focus on summon (inq-5), hiding a
  focused pad (inq-6, user: DEC-263 gap), the spawn half of REQ-017 (inq-10),
  where the commands live (inq-11).
- **Risks** — restore's repair rule demoting a `:pad` (inq-9); a hidden pad
  still covering lower tiers if it stays in the tier list (inq-3); consumers
  that assume two cells (inq-8).
- **Assumptions** — DEC-253's switch half already holds via `enter-context`'s
  overlay skip (inq-7, to test).
- **Shaping decisions in force** — DEC-252..255, 257, 258, 263, 267, 270.
- **Constraining governance** — ADR-002/004/005, DEC-094, DEC-194/262,
  REQ-017, REQ-038, PRD-001/003, DEC-223, POL-001/002, STD-001..003.

## Drafting obligations (2026-12-14, Codex review relayed by the user)

The relayed list said three; two arrived.

- **Claim admission contract (DEC-287).** Say how a claim supplies the
  destination pad and float box *before* placement (not only a post-adoption
  callback), and what happens when two pending predicates match one window
  (proposal: first registered wins, or a key-ordered rule — decide in draft).
  Phase 1 carries the live app-id check (ASM-006); the synthetic spawn fixture
  covers retry, expiry and late arrival.
- **End-to-end tests for the amendments.** DEC-284: two seats, pin takeover by
  a summoned pad, then pad hide — no snap-back. DEC-285: the first summon after
  a restart uses the restored pad history.

## Review passes (2026-12-14)

One hostile pass, RV-156 (two pi threads, then a cold Codex Sol pass); findings
and dispositions are on the ledger. A further pass is not needed before
planning: every finding was repaired or accepted and the repairs were verified
against the code by two pi threads. What one would probe, if run:

- the claim sweep and `window-claim-pending-p` together, as one state machine
  (bound / unmatched / expired / closed / context gone) — the area with the
  most repairs;
- the summoner's keyboard check against multi-seat sequences;
- `partitioned-contexts`' new shape against every restore repair path
  (DEC-262).

The plan's negative controls for routed findings (F-2 `control`; F-5, F-11..F-15
`probe`) live on RV-156 and `/plan` reads them there.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-14 · planned, ready (design relocked rev 82; RV-156, RV-157..159 concluded) · head 1a3aa8aa · SL-030

### Produced

- SL-029 (the seam and the pinned tier) — `needs` prerequisite.
- DEC-252..255 — the rulings SL-029/030 implement.
- `research/` under SL-029 and SL-030 (pre-design rounds, 2026-12-14).
- Design inquiry 2026-12-14: DEC-278, DEC-279, DEC-281..288 (all `shapes`
  SL-030); ASM-006; DEC-263 extended (pointer note → DEC-284).
- SL-032 (persist the shown pad) cut out, `needs` SL-030.
- Scope rewritten to the decisions; selectors added (chrome, style, commands,
  config, session, packages).
- `design.md`: nine sections (run rev 57); 23 design-target selectors; scope
  objectives 1/2/4/6 updated for the confirmed draft choices; RV-156 opened.
- `.doctrine/state/sl030-review-prompt.md` — hostile-pass brief (six probes).
- RV-156: 18 findings (pi ×2, Codex Sol), all verified; repairs in run rev
  61-64; F-9, F-15 tolerated (user). Design locked rev 67 (user "agreed").
- IMP-154 — single-pixel buffers for all one-fill chrome (from F-1).
- Scope objectives 4/5/6/7 reconciled with the RV-156 repairs.
- Plan: `plan.toml` (9 phases, order 01 02 09 03 04 05 06 07 08), `plan.md`,
  `commitment-ledger.toml` (358 rows, 25 retired). Plan reviews RV-157
  (commitments), RV-158 (sequencing), pi.
- DEC-289 supersedes DEC-286 (pad commands into src); design reopened at
  inq-15, RV-159, relocked rev 82.

### Learned

- The seam is the assumptions of two (research); pi's census (DEC-284/inq-8
  record in the run) lists every two-cell / pin-only site.
- `arrange` replans every shown cell each pass, so omission costs no stale-plan
  read (DEC-281).
- Restore drops every overlay but the pin (`src/wm/restore.lisp:210`) and pad
  focus history (`:174`) — DEC-285.
- Placing then moving a new window writes focus and the workspace's insertion
  hint — hence direct admission (DEC-287).
- River offers single-pixel-buffer and viewporter; orrery binds neither (DEC-288).
- Dim feasibility (pi, 2026-12-14, spot-verified): feasible-with-work; both
  protocol systems generate from XML on the search path; channels
  premultiplied u32 (20% black = a `#x33333333`); `wl_surface.damage` unchanged
  under a viewport. Unverified: river scaling the viewport on a WM surface.
- Notes' IMP-128 row had contradicted DEC-271 (maximise hides own tier only);
  corrected.
- River half of ASM-006 verified from source; the client half is phase 1's.
- Every ring/frame/outline strip is one fill (`rect-outline`), so a
  picture-keyed single-pixel branch would have moved all chrome (RV-156 F-1).
- `switch-drop` moves a switch on to the next window when its candidate
  leaves; pad departures must capture the window, not only its cell (F-11).
- An adoption-time signal wedges every manage sequence (window stays new);
  config-supplied inputs to adoption are checked at registration (F-5).
- `config/` in the repo is an untracked symlink to `~/.config/orrery`: nothing
  in it ships or is testable (RV-158 F-1). `pin`/`unpin` live there.
- Keys run functions of no arguments; a command with a parameter is bound
  through a closure (RV-159 F-2).
- The F-2 negative control fails only the hidden-pad test (RV-157 F-1).

### Open

- ASM-006 client half — live spawn-and-log in phase 1.
- DEC-288 live checks (viewport scaling; press-through) — the dim phase; shm
  fallback + backlog only for a scaling/buffer failure.
- Next: `/phase-plan` PHASE-01, then `/execute`.
- `pin`/`unpin` live only in the user's config, untested (DEC-289
  consequence) — candidate backlog item, not yet raised.
- Reconcile owes: RFC-003 §2.2 (send fills the slot) and §7 (toggle-floating,
  QUE-016 ownership) corrections; REQ-038 / PRD-001 wording per RFC-003 §6.

## Implementation run

Seat: `/super-orchestrator` (Opus), 2026-12-14, unattended. Working plan:
`orchestration.md` (not binding; design and `plan.toml` outrank it). Charters
A–G as there; Codex `gpt-6.2-sol` checkpoints after C and E.

- **Main copy** (user ruling): `/home/david/dev/orrery`, no workspace. Other
  sessions may write here. `jj st` before every commit; commit path-scoped
  (`jj commit -m … <paths>`), source then `.doctrine`. Never `git
  stash`/`checkout`, never bare `jj commit`, no rebase. `config/` is a symlink
  to the user's `~/.config/orrery`: no worker touches it.
- **Dirty at preflight**: only `.doctrine/slice/030/slice-030.toml` (the
  user's `ready` flip), committed with the `started` flip.
- **Host gate** (authoritative), repo root, always `nix develop -c …`:
  `just gate` — baseline 14727/14727, lint 0 warnings, 20 s (the "1 fatal
  ERROR condition" in the output is an intentional compile-failure test).
  `just integration` — baseline 1112/1112, exit 0, 87 s ("over its 75 s
  budget" is advisory). `just perturb` — host only. Never run a host gate and
  a pi compile at once (shared `~/.cache/common-lisp`).
- **pi forms** (probed 2026-12-14, cwd = repo root): `read` is read-only, has
  `just sbcl river foot jj doctrine git`; no `nix`, no `grim`; cannot see
  `~/.config/orrery`. `implement` writes the tree; `just test` and `just lint`
  run there. **`just integration` (and so `perturb`) cannot run in pi**: the
  form has no `XDG_RUNTIME_DIR`, headless river never comes up, every
  integration test hangs to timeout. Known sandbox-only gap, not a form
  change for tonight: workers run unit tests; the sub-orchestrator runs
  integration and perturb on the host. A pi green is a hint; the host gate is
  evidence.
- **Live checks** (ASM-006, PHASE-07 EX-5 capture) are the sub-orchestrator's,
  on the host (`grim` is on the host). foot only. No restart in any live check
  before PHASE-08.
- **Doctrine**: verbs run plainly from the repo root. `doctrine slice phase 30
  PHASE-NN --status …`; `record-delta 30 PHASE-NN --commit <sha>` after each
  `completed` flip; `slice verify-vt 30`.
- **Environment**: auto permission mode; background tasks enabled (spawns
  wake their parent); spawn depth unset (sub-orchestrators may spawn
  capsule-workers).
- **User rulings (2026-12-14)**: see `orchestration.md` § Rulings. User VHs
  (PHASE-05/06/07/08 VH-1) stay open for the morning report. Landing (`just
  promote`, `main`/`stable`) is the user's. Halt before `/audit`.

### PHASE-01 (charter A, 2026-12-14) — completed, `14466d99`

- **Gates (host)**: `just gate` 14849/14849, lint 0 warnings; `just
  integration` 1112/1112 (86.7 s, advisory over budget). `slice verify-vt 30`:
  VT-1..VT-5 PASS.
- **ASM-006 (EX-9)**: holds for foot. Headless river via the integration
  harness (`with-headless-river`/`with-orrery`), a temporary
  `sb-int:encapsulate` trace on `orrery.wm::adopt-new-windows` printing each
  new window's `window-app-id` (script in the session scratchpad, not
  committed): `foot --app-id pad-term` adopted with `app-id="pad-term"` on its
  first pass. Recorded on ASM-006 (body). VH-1 (the user confirms the launcher
  list) stays open.
- **Negative controls** (each restored byte-identical, `cmp`):
  `owned-windows`' fallback set back to `(cons cell (rest shown))` fails only
  `a-hidden-pad-owns-its-floats-above-the-current-context-and-the-pin` (VA-1);
  `drag-finish` without `display-as-rendered-p` fails only
  `a-swap-drag-released-after-a-summon-pad-in-the-same-drain-is-abandoned`
  ("the drop swapped after a summon-pad"). Both re-run on the final tests.
- **Existing tests rewritten**: one —
  `t/tiers.lisp` `shown-cells-are-the-current-cell-then-the-pinned-cell` →
  `display-cells-states-the-current-cell-the-pinned-cell-and-a-shown-pad`
  (EX-7). No other existing assertion changed.
- **New**: `t/pads.lisp` (12 tests), 7 drawn tests in `t/tiers.lisp`, 1 in
  `t/drag-session.lisp`; fixture `make-pad-wm` (`t/fixtures/wm.lisp`);
  `times-drawn`/`drawn-p`/`hidden-p` in `t/fixtures/requests.lisp` (for
  PHASE-04/05's drawn assertions); `display-as-rendered-p` in
  `src/wm/drag.lisp` (one statement of the rendered-stack rule).
- **Review**: RV-160 (pi judgement), 12 findings: 8 fixed, 3 tolerated (F-3,
  F-9, F-10), F-11 forwarded to PHASE-08: `src/model/restart-state.lisp`
  role docs and `partitioned-contexts` know no `:pad`, so a saved pad is
  demoted until PHASE-08.
- **pi**: red (implement, $0.11), green (implement, $0.08, stopped at the
  60-request ceiling with the tree complete; host gate found one fixture
  defect, fixed by hand), review (judgement, $0.12), repair (implement,
  $0.03). No Claude subagent spawned.
- **Forward (PHASE-02/09)**: `summon-pad` takes SEAT and ignores it
  (`declare ignore`); PHASE-02/09 drop that declaration. `ensure-pad` names
  the new pad through `name-context`, which tidies the sequence.

### PHASE-02 (charter B, 2026-12-14) — completed, `8dae3ce2`

- **Gates (host)**: `just gate` 14921/14921, lint 0 warnings; `just
  integration` 1112/1112. `slice verify-vt 30`: PHASE-02 VT-3, VT-4 PASS.
- **Shape**: `with-pad-departures` (not exported) is a thin macro over
  `capture-pad-departures` and `settle-pad-departures`
  (`src/wm/context.lisp`); the pointer test is `pad-departed-cell-p`. The one
  pointer clear is `forget-active-cell` (`src/wm/seat.lisp`), called by
  `forget-occurrences` and the pointer rule (EX-4). `move-to-context` captures
  when either end is a pad and settles only on `:moved`/`:detached`. A
  `declaim ftype` for `leave-mode` (mode.lisp loads after context.lisp), the
  file set's existing idiom.
- **Preview rule reading**: a captured preview whose window no shown cell
  holds is discarded by any pad operation (design: "no cell resolves it").
- **Negative control (VA-1)**: preview rule comparing cells only (no captured
  window) fails only
  `with-pad-departures-a-preview-whose-window-another-seat-sends-away-its-switch-is-discarded`
  (the F-11 test); run after green and again on the final tree; restored
  byte-identical (`cmp`).
- **Existing tests rewritten**: none. **New**: 11 tests in `t/pads.lisp`
  (seven design cases, a kept preview, a gone switch, an unresolved preview,
  unchanged/refused moves); fixture `stored-active-cell`
  (`t/fixtures/wm.lisp`).
- **Review**: RV-161 (pi judgement, with mutation checks per case), 5
  findings (3 minor, 2 nit), all fixed and verified; concluded.
- **pi**: red ($0.06), green ($0.06), review ($0.08), repair ($0.04) ≈ $0.24.
  No Claude subagent spawned.
- **Forward (PHASE-09)**: `summon-pad` still `(declare (ignore seat))`; its
  focus request goes after the `with-pad-departures` form returns, outside it.
  PHASE-04's `pad-arrival` runs under the macro (internal symbol, same file).

### PHASE-09 (charter C, 2026-12-14) — completed, `bed1d6bc`

- **Gates (host)**: `just gate` 14987/14987, lint 0 warnings; `just
  integration` 1112/1112. `slice verify-vt 30`: PHASE-09 VT-1..3 PASS.
- **Shape**: `floating-order` (`src/model/plan.lisp`, exported) is
  `show-floating`'s sort; `history-positions` now exported (orrery.wm reads
  it). `front-float (cell wm)` and `summon-target (pad seat wm)` in
  `context.lisp`; `summon-pad` requests focus after `with-pad-departures`
  returns, then records `wm-pad-summoner` = `(seat window cell)` from
  `keyboard-focus`; a NIL seat makes no request and records NIL. Hide clears
  the field inside its departures; show leaves it.
- **Controls** (each restored byte-identical, `cmp`): front float taken as the
  first of `floating-order` fails the two front-float tests; summoner
  recorded before the request fails
  `wm-pad-summoner-records-the-seat-and-where-the-summon-left-its-keyboard`;
  `summon-target` reading `seat-history` fails only
  `summon-focuses-the-stored-history-not-a-pending-preview` (RV-162 F-1).
- **Existing tests rewritten**: two PHASE-02 departure tests now have a second
  seat summon, since the summon's own `user-focus` ends the summoning seat's
  gesture (design § Focus):
  `with-pad-departures-a-pin-window-the-summoned-pad-takes-clears-the-pointer`,
  `with-pad-departures-an-unrelated-preview-is-kept`. No draw-order test
  changed.
- **New**: 4 tests in `t/plan.lisp`, 15 in `t/pads.lisp`; fixtures
  `floating-input-windows`, `floating-order-windows`, `drawn-floats`
  (`t/fixtures/plans.lisp`).
- **Review**: RV-162 (pi judgement), 8 findings: 6 fixed, F-3/F-4 tolerated;
  concluded.
- **pi**: red ($0.10), green ($0.07, request ceiling, tree complete), review
  ($0.05), repair ($0.05 + $0.02, request ceiling twice, tree complete) ≈
  $0.29. No Claude subagent spawned.
- **Forward (PHASE-04)**: `pad-arrival` reads `wm-pad-summoner` as `(seat
  window cell)` and compares with `keyboard-focus`; reuse `front-float` /
  `summon-target` rather than re-deriving.

### PHASE-03 (charter C, 2026-12-14) — completed, `ace0a511`

- **Gates (host)**: `just gate` 15072/15072, lint 0 warnings; `just
  integration` 1112/1112. `slice verify-vt 30`: PHASE-03 VT-1..3 PASS. VA-1:
  `grep -rn 'keyboard-on-pin-p\|with-pin-focus' src config t` empty.
- **Shape** (`src/commands/commands.lisp`): `keyboard-on-overlay-p`,
  `with-overlay-focus` (captures window and cell; gives back only when
  `showing-cell` is the same cell), `other-overlay-holding`,
  `overlay-description` ("the pinned context" / `pad "NAME"`). F-14 refusal:
  "window ~A is also in ~A; nothing changed." `overlay-context-p`
  (`src/wm/context.lisp`, exported) states the overlay-role test once;
  `overlay-cell-p` uses it.
- **Negative control (F-14)**: `toggle-floating` without the other-overlay
  refusal (`also` bound to NIL) fails only
  `toggle-floating-refuses-a-window-a-pad-and-the-pin-also-holds` and
  `toggle-floating-refuses-a-window-the-pin-and-a-hidden-pad-both-hold`; run
  after green and on the final tree; restored byte-identical (`cmp`).
- **Existing test rewritten**: `t/commands.lisp`
  `move-window-with-a-pin-focused-when-the-base-holds-it-unpins-it-alone`.
  It expected the keyboard to stay on the unpinned window in the base; under
  EX-1 (give back only to the same overlay cell, design § Focus "it could
  follow the window into a different tier") it now ends on the base's own
  focus. **User-visible change** — see Autonomy log.
- **Hand fix**: pi's green moved `take-focus` outside the `move-window` guard
  in `toggle-floating` (a refused move would still take focus); restored.
- **New**: 11 tests in `t/pads.lisp` (one written by the sub-orchestrator:
  attach to the current context, the case that exercises the give-back);
  fixture `base-pad-wm` (`t/fixtures/wm.lisp`).
- **Review**: RV-163 (pi judgement), 10 findings: 7 fixed, F-6/F-7/F-10
  tolerated; concluded.
- **pi**: red ($0.07), green ($0.06), review ($0.05), repair ($0.05) ≈ $0.23.
  No Claude subagent spawned.
- **Forward**: PHASE-05's commands use `overlay-context-p` and
  `with-overlay-focus`, not role compares.

### PHASE-04 (charter D, 2026-12-14) — completed, `33c1f285`

- **Gates (host)**: `just gate` 15259/15259, lint 0 warnings (unit 6.2 s, over
  its 5 s advisory budget; the 35 new tests take 0.01 s, so not this phase's);
  `just integration` 1112/1112. `slice verify-vt 30`: PHASE-04 VT-1..3 PASS.
- **Shape** (`src/wm/claims.lisp`): `window-claim` (design struct; its box is
  stored as a `rect`, converted from the checked list), `add-window-claim`,
  `window-claim-pending-p`, `remove-window-claim`, `window-claim-by-key`,
  `expired-claims (wm now)`, `stale-claim-p`, `sweep-window-claims`,
  `window-claim-for` (bound, else oldest match, binds), `admit-claimed-window`,
  `settle-adopted-claims` (remove all, then each callback through
  `call-guarded`; a closed window's claim gets no callback).
  `adopt-new-windows (wm &key now)` sweeps first and settles in an
  `unwind-protect` cleanup, so a loop that signals still settles the windows it
  adopted. `pad-arrival` (`context.lisp`, after `shown-pad`): one
  `with-pad-departures`, `user-focus` inside the four-condition `when`
  (guard read by hand).
- **Negative controls (VA-1)**, each run after green and again on the final
  tree, restored byte-identical (`cmp`): sweep moved inside the new-window loop
  fails `a-claim-whose-window-closes-before-adoption-is-released-by-the-next-sweep`
  (and the expired-claim test); the context-membership drop removed from
  `stale-claim-p` fails only
  `a-claim-whose-context-closed-is-dropped-and-the-window-lands-in-the-current-context`.
  Extra: `window-claim-for` without its bound branch fails only
  `a-claim-already-bound-to-a-window-takes-it-even-though-its-predicate-refuses-it`.
- **F-13 test** uses a removed sequence context: `remove-context` refuses a
  pad, and no verb closes a pad today; the claim is generic.
- **Existing tests rewritten**: none. **New**: 23 tests in `t/pads.lisp`;
  fixtures `arriving-window`, `app-id-p`, `floating-box-form` (requires a
  rect), `pad-arrival-claim` (`t/fixtures/wm.lisp`), `adopt-windows`
  (`t/fixtures/requests.lisp`).
- **Review**: RV-165 (pi judgement), 7 findings: F-1 (blocker, list box where
  a rect is required: a claimed cell's plan failed to evaluate) and F-2..F-5
  fixed; F-6 design line slip; F-7 (unguarded predicate) deferred; concluded.
- **pi**: red ($0.13, request ceiling, tree complete; one `&optional`+`&key`
  fixture fixed by hand), green ($0.06), review ($0.13), repair ($0.04) ≈
  $0.36. No Claude subagent spawned.
- **Forward (PHASE-05)**: `show-pad` registers `(add-window-claim pad
  predicate pad box :callback (lambda (w) (pad-arrival pad w)))`, keyed by the
  pad; check `window-claim-pending-p pad` before launching; on a synchronous
  spawn failure `remove-window-claim pad`. `add-window-claim` signals on a bad
  or NIL box before storing, so validate/launch order: claim first, then spawn.
  Its box argument is the config list `(x y w h)`; it stores a rect.

### Checkpoint 1 forward notes (RV-164, Codex Sol, 2026-12-14)

Read these before phase-planning PHASE-04 and PHASE-05.

- **PHASE-04 (`pad-arrival`)**: reuse `with-pad-departures` (the arrival runs
  under it), `keyboard-focus`, `user-focus`, `call-guarded`, and
  `summon-target`/`front-float` (which now pick only `attachable-p` floats,
  F-3). Before requesting focus from `wm-pad-summoner` = `(seat window cell)`,
  check the seat is still live and compare both recorded values (window and
  cell) with `keyboard-focus`. Any candidate window must be `attachable-p`
  (closed-before-reap windows are still members).
- **PHASE-05 (send / commands), RV-164 F-4**: do not compose "lift to float"
  then `move-to-context` naively. The float conversion
  (`context.lisp` ~618–642) mutates the source cell, hint and the issuing
  seat's selection without checking attachability; `move-to-context` refuses
  (NIL, no settlement) afterwards and leaves the lift behind. Resolve and
  validate pad, source and window (`attachable-p`) before any lift; honour the
  lift's result; let `move-to-context` own the move, its result and its single
  pad settlement; a failed lift must not fall through to the detach-only
  branch. A shared preflight beats copying the refusal checks.
- **PHASE-05**: `summon-pad` now signals an error for a non-pad or foreign
  context (F-7); commands resolve a pad by `ensure-pad`/name first. Reuse
  `ensure-pad`, `shown-pad`, `summon-pad`, `(setf pad-shown-p)`,
  `move-to-context`, `overlay-context-p`, `with-overlay-focus`.
- **Open for the user (F-5)**: direct `detach-window` from a shown pad does
  not run DEC-284's departure rules (another seat's preview of the window
  re-resolves to the pin, as for ordinary removal), while the equivalent
  detach-only `move-window` cancels it. The design does not list detach as a
  pad operation; not changed. PHASE-05 must not route detach through the
  departures without a ruling.

### PHASE-05 (charter E, 2026-12-14) — completed bar VH-1, `ca41b5e4` + `2bab16e5`

- **Gates (host)**: `just gate` 15383/15383, lint 0 warnings; `just
  integration` 1126/1126 (87 s, advisory over budget), the new
  `toggle-show-pad-launches-hides-and-shows-a-real-terminal` passes with a
  real foot; `just perturb` all pass (with the two new rows). `slice
  verify-vt 30`: PHASE-05 VT-1..4 PASS (delta recorded as the range
  `d6a268e1..2bab16e5`). VA-1: oracle read the exports and keymaps; no keymap
  in `src` binds a pad command; `facade-exports-public-api` passes.
- **Shape** (`src/commands/pads.lisp`): `pad-definition` (BOX NIL means
  `*default-pad-box*`, read at launch, so the default stays live),
  `define-pad` → `define-pad*` (replaces by name), `find-pad-definition`,
  `pad-box`, `pad-empty-p` (no attachable window), `launch-into-pad` (unless
  pending: `add-window-claim` with a `pad-arrival` callback closing over the
  WM, then spawn; a spawn error removes the claim and propagates),
  `send-float-first-p`, `send-window-to-pad`. `show-pad` refuses a bad box
  before `ensure-pad`; `toggle-show-pad` hides when NAME's context is the
  shown pad.
- **Negative controls** (restored byte-identical, `cmp`): `launch-into-pad`
  without the pending check fails only
  `toggle-show-pad-while-the-claim-is-pending-spawns-nothing` (EX-4); extra:
  send-to-pad without the `attachable-p` preflight fails only
  `send-to-pad-refuses-a-window-closed-before-the-reap-and-changes-nothing`
  (F-4: the lift changed the WM and made the pad).
- **Existing tests rewritten**: none. **New**: 22 tests in `t/pads.lisp`
  (one, the no-box lift, written by the sub-orchestrator for RV-166 F-2), 1 in
  `t/pads-headless.lisp` (suite `pads-headless`, registered in
  `orrery/integration`); fixtures `recording-spawn`, `pad-command-wm`
  (`t/fixtures/wm.lisp`); config home `t/fixtures/config-homes/pads/`.
- **Hand fixes**: pi's perturb row was an unreadable string (format `~`
  continuations inside a form that is `~A`-inserted, and an unescaped quote);
  `pads` needed `:depends-on ("commands")` (the module is not serial); the
  integration test called an unexported `focused-window` and switched with
  `next-context` (no second context): now `switch-context "elsewhere"`;
  messages name `window-id`, not the struct.
- **Review**: RV-166 (pi judgement + oracle), 10 findings: F-1/F-2/F-7/F-8/F-9
  fixed, F-3/F-4/F-5/F-6/F-10 tolerated with reasons; concluded.
- **pi**: red ($0.11, request ceiling; continuation $0.05, request ceiling,
  tree complete), green ($0.06), review ($0.08) ≈ $0.30. No Claude subagent
  spawned.
- **VH-1 (user, open)**: in a live session, no restart, evaluate in the REPL
  (or add to `~/.config/orrery/init.lisp` and load it live):

  ```lisp
  (define-pad "term" :command "foot --app-id pad-term" :app-id "pad-term")
  (bind "Super+t" (lambda () (toggle-show-pad "term")))
  ```

  Super+t launches foot into the pad (focused, floating at 1/5 1/5 3/5 3/5);
  Super+t hides it; switch workspace; Super+t shows the same window again.
  A restart before PHASE-08 demotes the pad to a workspace.
- **Forward (checkpoint 2)**: the claim/command state machine as the user
  meets it — *bound*: a pending claim makes a showing toggle launch nothing;
  *unmatched*: the window lands at arrival via `pad-arrival`, focused only
  while the summoner's keyboard is unmoved; *expired* (10 s, `add-window-claim`'s
  default lifetime) or *spawn failed*: the next showing toggle launches again;
  *closed before adoption*: released by the sweep; *context gone*: no verb
  closes a pad today. REQ-017 as the user meets it: a failed or expired launch
  leaves the pad **shown and empty** (dimmed, from PHASE-06), so the next press
  hides it and the press after launches again — two presses to retry, not one.
  `define-pad` requires `:app-id`/`:match` and `:command`/`:spawn` (RV-166
  F-6, tolerated); a bad box refuses every show of that pad, not only
  launches (F-5).

### Checkpoint 2 forward notes (RV-167, Codex Sol, 2026-12-14)

Read these before phase-planning PHASE-06, PHASE-07 and PHASE-08.

- **Repairs landed** (`8f48406c`, `61e6593e`): claim abandonment is one
  predicate (`claim-expired-p`, `claim-abandoned-p`) read by
  `window-claim-pending-p` and `sweep-window-claims`; `launch-into-pad` drops
  its own claim on any abnormal exit from the spawn (`unwind-protect`), not
  only an `error`; `send-to-pad` runs `check-pad-name` (ensure-pad's refusals,
  writeless) then a lift preflight (`lift-boxes`, extracted from
  `toggle-floating-in-context`) before `ensure-pad`, so a refused send makes no
  pad (supersedes the PHASE-05 autonomy line on RV-166 F-3).
- **PHASE-06 (dim)**: derive the dim from the composed, drawn tier and the
  visible placement (`wm-tiers`, what `render` sends), not a fresh plan of the
  pad's cell: `pad-drawn-p`-style fresh plans miss render-only regressions
  (F-7). The real-foot test now checks show/hide requests in render brackets
  (`rendered-request-p` in `t/pads-headless.lisp`): reuse it for the dim's
  requests.
- **PHASE-07 (single-pixel buffer)**: reuse the chrome buffer replacement and
  retirement path; one capability check for both buffer and viewport choice.
- **PHASE-08 (restore)**: claims are transient: clear them through
  `claims.lisp` (its only writer), never by touching `wm-window-claims`; check
  that the first summon after a restore uses the restored focus history.
  `pad-context-p` needs an installed WM overlay: do not reuse it to partition
  a restore snapshot.
- **Open for the user**: RV-167 F-2 (a signalling user `:match` aborts
  adoption until the claim expires; supersedes RV-165 F-7's audit deferral)
  and F-3 (retry takes two presses against the design's "next toggle"). Both
  escalated; no code changed.

### PHASE-06 (charter F, 2026-12-14) — completed bar VH-1, `dcde2e96`

- **Gates (host)**: `just gate` 15485/15485, lint 0 warnings; `just
  integration` 1133/1133 (the real-foot pad test now also checks the dim's
  surface is attached in a render bracket after the show, `rendered-request-p`
  on its `wl_surface`, and gone after the hide); `just perturb` all pass
  (`:pad-dim "#ff00ff66"` in the perturbed style). `slice verify-vt 30`:
  PHASE-06 VT-1..3 PASS. VA-2: the perturbed style sets `:pad-dim`; every dim
  test builds its own style (`#x11223344`); none asserts the default.
- **Shape**: `style-pad-dim` (make-style default `#x00000033`, like the float
  defaults; not in `default-style`); `pad-dim-key`, `pad-dim-item`
  (`src/model/chrome.lisp`); `plan-places-visible-window-p`
  (`src/model/plan.lisp`); `pad-dim-chrome` (`src/wm/wm.lisp`: output with
  area, style, a visible placement in the composed plan), put first in the
  shown pad's tier by `tier-chrome` inside its drawn-tiers branch;
  `stack-operations` raises `:pad-dim` first.
- **Negative control** (restored byte-identical, `cmp`): the dim made for the
  pad tier outside the `drawn-tiers` branch fails only
  `a-shown-pad-above-a-fullscreen-window-asks-for-no-pad-dim`.
- **VH-1 stacking pre-check (unattended, numbers)**: over base tiles + base
  floats + pin + pad, `raise-operations` puts `(:raise-chrome (:pad-dim))`
  right after the pin's last op `(:top d)`, before the pad float's rings and
  `(:top p)`, and before every selection and swap outline raise
  (`a-pad-dim-raises-after-the-pin-and-before-pad-rings-and-outline`). The
  look and the press passing through stay the user's (VH-1).
- **Existing tests rewritten**: none. **New**: 8 in `t/chrome.lisp`, 1 in
  `t/style.lisp`; the real-foot test in `t/pads-headless.lisp` extended (runs
  under its own style with `:pad-dim`).
- **Hand fixes**: pi's red test wrote `(with-session nil (test-style ...))`,
  which reads as an empty argument list and a body, so the rest of the test
  ran outside the session (orrery not running; lint and `just test` cannot
  see it, integration only); fixed to `(with-session (nil (test-style ...)))`.
  The dim's construction moved out of `tier-chrome` into `pad-dim-chrome`.
- **Review**: RV-168 (pi judgement), 8 findings: F-3/F-4/F-5 fixed, F-1/F-2/
  F-6/F-7/F-8 tolerated with reasons; concluded.
- **pi**: red ($0.17), green ($0.07), review ($0.06 incl. continuation) ≈
  $0.30. No Claude subagent spawned.
- **VH-1 (user, open)**: no restart. With a pad shown and a window in it (the
  PHASE-05/VH-1 snippet): the desktop below is dimmed 20% black, the pad
  window and its ring are above the dim, and a click on a dimmed window reaches
  it.

### PHASE-07 (charter F, 2026-12-14) — completed bar VH-1, `def8d587`

- **Gates (host)**: `just gate` 15540/15540, lint 0 warnings; `just
  integration` 1142/1142. `slice verify-vt 30`: PHASE-07 VT-1 PASS.
- **EX-5 (live, unattended, holds)**: headless river 0.6 offers
  `wp_viewporter`, `wp_single_pixel_buffer_manager_v1` and
  `zwlr_screencopy_manager_v1` (wayland-info). Capture
  (`.doctrine/state/slice/030/ex5-capture.lisp`, sampler `ex5-sample.py`):
  a tiled foot, the fixture pad "scratch" (foot, box 1/4 1/4 1/2 1/2) shown
  under a style with `:pad-dim #x00000033`, `grim -t ppm` with the pad shown
  and hidden, 1280x720. The dim's chrome surface held a `wp-viewport` and its
  buffer no pool (single-pixel path). Pixels: everywhere outside the pad box,
  corners and edges included (e.g. (64,36), (1216,684)), shown (18,19,26) vs
  hidden (22,24,32), ratios 0.818/0.792/0.812 = round(0.8 c), 20% black
  composited; inside the pad box (640,360) equal (22,24,32), ratio 1.0. A
  64x24 map is dimmed everywhere but the pad's 1/4..3/4 rectangle. So river
  scales the one pixel to the full output. The look by eye stays the user's
  (VH-1).
- **Shape**: two optional WM globals (`wm-viewporter`,
  `wm-single-pixel-buffers`) bound in `connect`, destroyed by
  `release-global` at teardown; `single-pixel-item-p` (the one check: key
  kind `:pad-dim` and both globals) read by `prepare-buffer`
  (`prepare-single-pixel-buffer` / `prepare-shared-buffer`, the old body
  unchanged) and `give-chrome-role` (viewport in the new `chrome-surface`
  slot); `emit-buffer` sets the destination before the attach;
  `destroy-chrome-surface` destroys the viewport before the surface;
  `premultiplied-rgba` (`src/model/style.lisp`, half up).
- **Negative control** (none named by the plan; restored byte-identical,
  `cmp`): `single-pixel-item-p` without the key-kind check fails only the
  ring-keeps-wl-shm and bar-gets-no-viewport tests.
- **Existing tests rewritten**: none. **New**: 10 in
  `t/chrome-applier.lisp`, 1 in `t/shutdown.lisp`; `t/headless.lisp`
  observes the viewporter, viewport and single-pixel manager and allows their
  destroys after stop.
- **Review**: RV-169 (pi judgement), 7 findings: F-1/F-2/F-3/F-6/F-7 fixed,
  F-4/F-5 tolerated; concluded.
- **pi**: red ($0.13), green ($0.09), review ($0.06) ≈ $0.28. No Claude
  subagent spawned.
- **VH-1 (user, open)**: no restart. With a pad shown and a window in it, the
  dim covers the whole output at 20% black. No log line names the buffer kind
  (RV-169 F-5, tolerated); read it in the REPL instead:
  `(orrery.session:call-in-wm (lambda () (let ((s (find '(:pad-dim) (orrery.wm::live-chrome-surfaces orrery.wm:*wm*) :key (lambda (s) (orrery.model:chrome-item-key (orrery.wm::chrome-surface-item s))) :test #'equal))) (and s (orrery.wm::chrome-surface-viewport s)))))`
  — a `WP-VIEWPORT` means the single-pixel path.

### PHASE-08 (charter G, 2026-12-14) — completed bar VH-1, `e51617c6`

- **Gates (host, final tree)**: `just gate` 15621/15621, lint 0 warnings;
  `just integration` 1142/1142; `just perturb` all pass (POL-002, slice
  close). `slice verify-vt 30`: every VT of every phase PASS (PHASE-08
  VT-1, VT-2 included).
- **Shape**: `partitioned-contexts` → `(values sequence pin pads notes)`, one
  pass, a local `demote` pushing the context with its note (new note: "is a
  pad with no name"); nameless = name NIL or `""`; reads only
  `saved-context-role`/`-name` (no `pad-context-p`). `built-restore` slot
  `overlays` (pin, saved or fresh, then pads); `build-restore` mints the
  sequence, saved pin, pads, then blank base, fresh pin (unchanged order for
  a padless file); `built-focus` over sequence + overlays;
  `report-overlay-tiles` (pin's line text unchanged; a pad's line "the pad
  \"term\" holds …"); `install-restore` sets `wm-overlays`, NILs the three pad
  fields, and calls `drop-window-claims` (new, `src/wm/claims.lisp`, still
  the only writer). `context-facts` docstring names `:PAD` (RV-160 F-11
  closed). `src/wm/context.lisp` pad-section header names install-restore as
  the one other writer. Restore and install touch neither single-pixel
  global.
- **Negative controls** (final tree, restored byte-identical, `cmp`):
  `partitioned-contexts` keeping a nameless pad fails only
  `a-nameless-pad-joins-the-sequence-with-a-note` and
  `a-nameless-saved-pad-comes-back-as-a-workspace-with-a-note`; extra:
  `built-focus` without the pads fails only
  `summon-pad-after-restore-focuses-the-pads-most-recent-saved-window`
  (without the history `front-float` picks the other float).
- **Existing tests rewritten** (destructure the new values, intent kept):
  `partitioned-contexts-keeps-the-sequence-and-the-one-pinned-context`,
  `a-second-pinned-context-or-an-unknown-role-joins-the-sequence`,
  `a-file-of-only-a-pinned-context-has-no-sequence`,
  `partitioned-contexts-does-not-change-its-input` (`t/restart-state.lisp`).
  Fixture `cell-forms` (`t/fixtures/restore.lisp`) now reads the sequence
  only (RV-170 F-3).
- **New**: 4 in `t/restart-state.lisp`, 6 in `t/restore.lisp` (pads come
  back, pad before the pin, nameless pad as workspace, held pad + claim
  cleared by install, first summon uses restored history, pad tile
  reported).
- **Review**: RV-170 (pi judgement + oracle: EX-1..EX-4 hold), 7 findings:
  F-1/F-2/F-3/F-6/F-7 fixed by the sub-orchestrator, F-4/F-5 tolerated;
  concluded.
- **pi**: red ($0.08), green ($0.03), review ($0.06) ≈ $0.17. No Claude
  subagent spawned.
- **VH-1 (user, open)**: with the PHASE-05 snippet loaded, show the pad
  "term" holding a foot (Super+t), hide it or leave it shown, then restart
  orrery (the restart that keeps windows). Observe: no pad is shown and no
  dim is drawn; the foot is not on any workspace; Super+t (`toggle-show-pad
  "term"`) shows the same foot, focused, with no new launch. A claim pending
  at the restart is dropped (accepted, design § Install keeps every pad).

## Autonomy log

One line per envelope decision: phase · what · why · tier (decided / deferred / escalated).

- preflight · integration/perturb host-only; pi runs unit tests and lint · pi form lacks `XDG_RUNTIME_DIR` · decided
- PHASE-01 · VT-4 test's drag target moved from `(600 . 300)` (under the pin) to `*over-b*`, as the file's other swap tests use · pi's fixture asserted no swap target; test intent unchanged · decided
- PHASE-01 · ASM-006 trace run as an `sb-int:encapsulate` in a scratch script over the integration harness, not from SLY · same temporary trace, no live session needed, not committed · decided
- PHASE-01 · RV-160 F-3/F-9/F-10 tolerated with reasons on the ledger; F-11 (restore knows no `:pad`) forwarded to PHASE-08 · PHASE-08 owns restore · deferred
- PHASE-02 · `with-pad-departures` placed before `summon-pad` (macro must precede its users), not after `shown-pad` as the brief said · compile order · decided
- PHASE-02 · F-1 test drives the internal macro with a body that ends the gesture: no real pad operation empties a switch · the clause is otherwise untestable · decided
- PHASE-09 · `summon-pad` with a NIL seat makes no request and records NIL in `wm-pad-summoner` · design silent; `pad-arrival` needs a live seat anyway · decided
- PHASE-09 · two PHASE-02 departure tests rewritten so a second seat summons · the summon's own focus request ends its seat's gesture (design § Focus); test intent kept · decided
- PHASE-09 · `history-positions` exported from orrery.model · `front-float` in orrery.wm reads it · decided
- PHASE-03 · rewrote `move-window-with-a-pin-focused-when-the-base-holds-it-unpins-it-alone`: an unpinned window the base also tiles no longer keeps the keyboard · EX-1 and design § Focus state the same-overlay-cell rule; no DEC governs the old outcome; reversible · decided (flagged for the user)
- PHASE-03 · `overlay-context-p` added in `src/wm/context.lisp` (outside the phase sheet's one-file scope) · RV-163 F-5, removes a third copy of the role test · decided
- PHASE-03 · F-14 refusal applies to any other overlay holding the window, a hidden pad included · design text "an overlay other than the one the keyboard is in also holds"; mirror test uses a hidden pad (the shown-pad mirror is unreachable) · decided
- checkpoint 1 · RV-164 F-3/F-7 fixed before PHASE-04 (`d792dfc8`): summon skips closed floats; `summon-pad` errors on a non-pad · design rule ("live floats") and the shown-pad invariant; no behaviour the design does not name · decided
- checkpoint 1 · `pad-context-p` replaces five open-coded `:pad` role compares in `context.lisp` · in-slice refactor, no design-named symbol renamed · decided
- checkpoint 1 · RV-164 F-4 forwarded to PHASE-05 (send must validate before lifting) · not reachable until the send command exists · deferred
- checkpoint 1 · RV-164 F-5 (direct `detach-window` from a pad runs no DEC-284 departures) not changed · the design's pad-operation list omits detach; extending it is a behaviour the design does not name · escalated
- PHASE-04 · `adopt-new-windows` gains `&key now` · test seam for the sweep's clock; design passes `now` to `expired-claims` · decided
- PHASE-04 · claims.lisp is the only writer of `wm-window-claims` (design § The claim and EX-1 say wm.lisp) · the design's code-impact table puts the claim surface in claims.lisp; line slip for reconcile (RV-165 F-6) · decided
- PHASE-04 · a claim stores its box as a `rect` converted from the checked list · every floating box is a rect; the list broke plan evaluation (RV-165 F-1) · decided
- PHASE-04 · settle runs in `unwind-protect` and skips a closed window's callback · a loop that signals left adopted windows' claims unsettled (RV-165 F-2); design: a callback cannot stop the rest of the sequence · decided
- PHASE-04 · a claim predicate that signals is not contained (RV-165 F-7) · design guards callbacks only; guarding predicates is a behaviour it does not name; PHASE-05's predicate is orrery's own · deferred (audit)
- PHASE-05 · `pad-definition` BOX NIL means `*default-pad-box*` read at launch, not copied at definition · keeps the shipped default live and the perturb row meaningful; EX-1 "box defaults to `*default-pad-box*`" holds · decided
- PHASE-05 · `define-pad` signals without `:app-id`/`:match` or without `:command`/`:spawn` · a default match of `(equal nil app-id)` would claim any window lacking an app id; a pad with no launcher needs no definition (RV-166 F-6) · decided (audit)
- PHASE-05 · `show-pad` refuses a definition with a bad box on every show, before `ensure-pad` · defcommand check-then-change; EX-5 "refuses the toggle" (RV-166 F-5) · decided
- PHASE-05 · `send-to-pad` refuses a tile no box can be lifted for, after `ensure-pad` (a named empty pad may remain) · lifting before `ensure-pad` would leave a lift behind when the name is a workspace's (RV-164 F-4); RV-166 F-2/F-3 · decided
- PHASE-05 · `send-to-pad` warns on `:moved` as well as `:detached` · EX-2 "as `unpin` does"; the user's `unpin` warns on both · decided
- PHASE-05 · `detach-window` untouched (RV-164 F-5 still open for the user) · escalated at checkpoint 1 · unchanged
- checkpoint 2 · RV-167 F-4..F-11 fixed (`8f48406c`, `61e6593e`): coverage (F-4/F-5/F-7/F-10), claim abandonment shared (F-6), spawn cleanup on any non-local exit (F-8), refused send makes no pad and names the collision first (F-9/F-11) · correctness and in-slice refactor; no design-named symbol renamed; `check-pad-name`, `lift-boxes`, `claim-abandoned-p` new · decided
- checkpoint 2 · RV-167 F-12/F-13 tolerated (a second lift plan and repeat name lookups per user send) · per-command cost, shape kept simple · decided
- checkpoint 2 · RV-167 F-2 (a signalling user `:match` aborts adoption until expiry) not fixed · predicate containment policy is a behaviour the design does not name · escalated
- checkpoint 2 · RV-167 F-3 (retry needs two presses; design says "the next toggle") not fixed · one-press retry changes design-stated toggle dispatch · escalated
- PHASE-06 · `:pad-dim`'s default lives in `make-style` (like the float defaults), not in `default-style` · one place for the default; the perturb row still overrides it · decided
- PHASE-06 · RV-168 F-2 (facade exports no `style-pad-dim`) tolerated · the facade exports no float-* reader either; the design names none · decided
- PHASE-07 · EX-5 checked unattended in headless river with `grim` (screencopy offered) and pixel numbers; holds, so the single-pixel path stays and the phase is completed bar VH-1 · charter's unattended attempt; numbers match 20% black over the full output · decided
- PHASE-07 · `premultiplied-rgba` lives in `src/model/style.lisp` beside `colour` · pure colour arithmetic, tested without a compositor · decided
- PHASE-07 · RV-169 F-5 (no log line naming the buffer kind, PHASE-07 VH-1's wording) tolerated · a log line is a behaviour no EX names; the kind is readable in the WM (REPL form in the phase notes) · decided (flagged for the user)
- PHASE-07 · `t/headless.lisp` observes the three new interfaces and allows their destroys after stop · the teardown check would otherwise not see the new globals' release · decided
- PHASE-08 · install-restore clears the three pad fields without `with-pad-departures` (RV-170 F-2) · startup install replaces every cell; `active-cell` revalidates against `shown-cells`; design lists install's writes without departures · decided
- PHASE-08 · RV-170 F-4 (`report-overlay-tiles` repeats `overlay-description`, which lives in orrery.commands above orrery.wm) not moved · outside the phase's files · deferred (audit)
- PHASE-08 · `cell-forms` fixture reads `wm-contexts` (sequence) only (RV-170 F-3) · with pads restored it returned overlay cells against its docstring · decided
- post-run repair · a claim `:match` that signals is no match, reported via `call-guarded` naming the claim's context; the claim stays pending and expires normally (`2532846f`, `bc249bfd`) · RV-167 F-2 ruling (a), supersedes RV-165 F-7 · decided (user ruling 2026-12-15), design text owed at /reconcile: § The claim / § Adoption with claims (predicate guard)
- post-run repair · `with-overlay-focus` gives the keyboard back when the window's showing cell is the same overlay cell or not an overlay cell, so it follows a window out of an overlay into the base, never into another overlay; affects `move-window` and `detach-window` (no departures added, RV-164 F-5 ruling kept) and restores `move-window-with-a-pin-focused-when-the-base-holds-it-unpins-it-alone` (`8d06049a`, `bc249bfd`) · unpin-keyboard ruling "amend" · decided (user ruling 2026-12-15), design text owed at /reconcile: PHASE-03 EX-1 and design § Command helpers table + "same-overlay test" paragraph (~l. 480-487)
- post-run repair · `toggle-show-pad` launches instead of hiding when NAME is the shown pad, empty, defined and with no claim pending (`pad-relaunchable-p`); four two-press tests rewritten (`4bd35aa0`, `bc249bfd`) · RV-167 F-3 ruling (b) · decided (user ruling 2026-12-15), design text owed at /reconcile: command table row (l. 861) and "toggle is exactly hide-pad or show-pad" (l. 871)

## Implementation run — seat summary (2026-12-14)

All 9 phases `completed` (PHASE-05/06/07/08 bar their user VH-1) in the main
copy, `def8e48b..63ddf44c`; halted before `/audit` (user ruling). Final tree:
gate 15621/15621, lint 0; integration 1142/1142; perturb all pass (POL-002);
`verify-vt 30` passes every phase's VTs. EX-5 held live (single-pixel dim,
20% black composited; DEC-288 fallback not needed). Reviews: per-phase
RV-160..163, 165, 166, 168..170; checkpoints RV-164 and RV-167 (Codex
`gpt-6.2-sol`). No Sonnet/Opus spawns below the seat; pi about $3 all told.

Open for the user: RV-164 F-5 (detach-window from a pad and DEC-284
departures); RV-167 F-2 (a signalling `:match` stalls adoption until the claim
expires; recommended: treat as no-match, reported via `call-guarded`); RV-167
F-3 (retry takes two presses vs the design's "next toggle": reword, or
relaunch on a shown empty pad); unpin keyboard now lands on the base's focus
(PHASE-03, per EX-1 and design l. 487: accept, or amend); VH-1 for PHASE-05,
06, 07, 08 (instructions in each phase record above). Deferred items for
`/audit` → `/reconcile` are in the Autonomy log. Landing is the user's.

### User rulings on the run's escalations (2026-12-15)

- **RV-164 F-5** — direct `detach-window` from a pad is not a pad operation;
  it does not run DEC-284's departures. Behaviour stays as built. Reconcile:
  state it in the design's list of pad operations.
- **RV-167 F-2** — option (a): a claim `:match` that signals counts as no
  match, reported through `call-guarded`; the claim expires normally.
  Supersedes RV-165 F-7's deferral. Implemented as a post-run repair;
  reconcile records it in the design (claims).
- **Unpin keyboard (PHASE-03)** — amend: the keyboard should follow the
  unpinned window into the base when the base presents it. Do not reopen or
  relock the design now: carry the amendment to `/reconcile`, with the code
  change (`with-overlay-focus`) as a post-run repair.
- **RV-167 F-3** — option (b): `toggle-show-pad NAME` launches instead of
  hiding when NAME is the shown pad, it is empty, has a definition and has no
  pending claim; one press retries. Implemented as a post-run repair;
  reconcile adds the exception to the command table (design l. 861, 871).

### Post-run repairs (2026-12-15)

Three repairs per the rulings above, in the main copy: `2532846f` (claim
predicate guard), `8d06049a` (keyboard follows into the base), `4bd35aa0`
(one-press retry), `bc249bfd` (RV-171 fixes). Final tree: gate 15644/15644,
lint 0; integration 1142/1142; perturb all pass; `verify-vt 30` 26/26 PASS.

- **Negative controls** (each restored byte-identical, `cmp`): predicate
  guard removed fails only the new predicate test; `with-overlay-focus` back to
  same-cell-only fails only the two follow tests; with any overlay allowed it
  fails `move-window-of-a-pad-window-into-the-pin-leaves-the-keyboard-in-the-base`;
  `pad-relaunchable-p` → NIL fails the three retry tests; without
  empty-and-defined it fails the three hide-row tests (non-empty, undefined,
  same window again); without the pending check it fails
  `toggle-show-pad-while-the-claim-is-pending-spawns-nothing`; retry via
  `launch-into-pad` fails the summoner test (pi's run).
- **Existing tests rewritten**: `move-window-with-a-pin-focused-when-the-base-holds-it-unpins-it-alone`
  (t/commands.lisp, back to the pre-PHASE-03 outcome);
  `toggle-show-pad-after-a-spawn-that-signals-launches-again`,
  `toggle-show-pad-after-an-expired-claim-launches-again`,
  `toggle-show-pad-of-a-pad-whose-spawn-signals-a-serious-condition-leaves-no-claim`,
  `toggle-show-pad-of-an-empty-shown-pad-hides-it` → `...-without-a-definition-hides-it`.
  PHASE-03's pads EX-1/EX-4 tests needed no change.
- **Review**: RV-171 (pi judgement), 7 findings: F-1..F-6 fixed, F-7 tolerated;
  concluded.
- **pi**: repair 1 $0.01, repair 2 $0.03, repair 3 $0.01, review $0.13
  (request ceiling, answer complete), fixes $0.06; ≈ $0.24 total. No Claude
  subagent.
