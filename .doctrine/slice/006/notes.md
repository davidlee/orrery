# Notes SL-006: Modal and prefix keymaps

## Scoping session (2026-12-04)

- Opened from IMP-006 after IMP-002 was resolved (fulfilled by SL-002).
- User: the Super+Tab switcher is in scope ("Q1 yes"), and the work warrants
  a slice. Agreed lean ceremony: targeted research, design focused on the
  real decisions, no adversarial review unless the design surfaces something
  hard. If the switcher proves slice-sized, split it to the backlog.
- Research: three pi threads, `research/research.md` (gitignored runtime
  evidence; raw output in `research/raw/`). The user pulled
  `~/.local/src/river` during the round (HEAD `v0.5.0-12`); xkb sources are
  identical to `v0.5.2`.

## Design triage (2026-12-04)

Design run `dr-01a240a6…`.

- **Constraining governance:** ADR-002, ADR-003, POL-001, REQ-004,
  SL-002 DEC-003, DEC-004, DEC-005, DEC-006, DEC-008, DEC-009, DEC-010,
  ISS-005 (resolved; stop guard). Detail in `research/research.md` Thread 1.
- **Shaping decisions (accepted):** the switcher is in scope (user, Q1).
- **Open questions** (the inquiry graph; `doctrine design tree SL-006`):
  per-seat mode state and transitions; exit rules and the cancel key;
  binding objects on a switch (destroy vs disable); the per-seat bindings
  object and modifier watching; key eating; the switcher; verification;
  governance owed.
- **Risks:**
  - A seat stuck in a key-eating mode leaves the keyboard unusable.
  - Fast tap: river has no modifier snapshot, so a release before
    `modifiers_watch` lands is never reported (research X2).
  - Destroying the bindings-seat while eating is armed silently eats the
    next key (research Q4).
  - A second `get_seat` on a live seat kills the connection (research Q2).
  - Keys typed between a mode key and its manage sequence's
    `manage_finish` miss the mode (research X1). Inherent. (Refuted:
    RV-023 F-8; river holds input while a manage sequence is due.)
- **Assumptions:** generated names for `river_xkb_bindings_seat_v1`
  requests follow the existing pattern (confirm after a build); wtype holds
  a modifier across keys within one run (man page); explicit `-m` produces a
  `modifiers_update` (to confirm in the first headless run).

## inq-switch-bindings settled (2026-12-04)

Disposed at run rev 12 → DEC-052 (destroy/create, no disable/enable). User
chose A as presented.

- Side note from the user: PRD-002's *command* entry now reads "A named
  function that a key binding, the user at the REPL, or an external program
  can invoke. Never 'action'." SL-006 records say *command*, not *action*.

## inq-mode-state settled (2026-12-04)

Disposed at run rev 14 → DEC-053 (replace, not stack; every exit returns to
root). User: sticky modes are wanted (resize: tap Left n times, Escape to
root) but need no stack. REPL `enter-keymap` / `leave-keymap` were stated
defaults, not objected to.

## inq-exit-rules settled; passthrough added (2026-12-04)

Disposed at run rev 16 → DEC-054 (one exit rule per keymap: one-shot,
sticky, on modifier release; cancel keys injected, default Escape; held
modifiers added in on-release keymaps). User chose A (injected).

- User aside: "we probably want a [built-in] mode / binding like Mod+Esc to
  toggle raw passthrough, with only the same binding to exit it". Taken into
  scope (slice-006.md) and declared as inq-passthrough (rev 17,
  user-directed). It needs an opt-out of cancel injection (DEC-054
  consequence) and of key eating (inq-eating).
- User follow-up: Escape and C-g both abort. DEC-054's default cancel keys
  amended to ("Escape" "Ctrl+g").

## inq-seat-object settled (2026-12-04)

Disposed at run rev 19 → DEC-055 (one bindings-seat per seat, made in
reconcile, destroyed in the seat reap; derived watch mask; per-seat modifier
state). User: "A. Likely to only be Super for me." Lifecycle and modifier
state were stated defaults.

## inq-eating settled (2026-12-04)

Disposed at run rev 20 → DEC-056 (eating is a keymap property, default on
for non-root; re-arm every sequence; cancel on leaving and before stop). User
accepted the proposal as presented.

## inq-passthrough settled (2026-12-04)

Disposed at run rev 21 → DEC-057 (Super+Escape toggles
`*passthrough-keymap*`: sticky, no cancel keys, no eating). User accepted.

## inq-switcher settled (2026-12-04)

Disposed at run rev 22 → DEC-058 (switch-window command; effective-history
preview; pending switch is mode-scoped data settled by the leave
transition). The user rejected the leave hook (A) citing DEC-019 ("no
hooks"; ADR-003 likewise); C was offered instead and accepted.

## inq-verification, inq-governance settled; inquiry complete (2026-12-04)

- DEC-059 (verification) and DEC-060 (governance owed), both accepted as
  proposed at run revs 23–24.
- RSK-005 created (stuck key-eating mode); SL-006 references it. This moved
  the governance edges, so governance-confirmed needs renewing.
- Runbook inquire.knowledge and inquire.scope discharged (rev 25–26).

## Codex warm-up on the inquiry (rev 26) — adjudicated (2026-12-04)

The user relayed a Codex warm-up review. Each claim was checked against
source; all four hold.

1. Root binding does not pre-arm the Super watch (DEC-055 × DEC-058):
   holds by construction. → inq-command-entry, DEC-061 (command trait).
2. Cancel just before stop is lost: holds. river 0.5.2
   `WindowManager.zig:137-170`: `stop` → `handleDestroy` makes seats inert
   (`:147`) before `manageFinish` (`:156`); inert resets the bindings-seat's
   buffered requests. → inq-stop-order (open).
3. Window adopted mid-preview erased by commit: holds (`adopt-window`
   raises in stored history, `src/wm/wm.lisp:106-110`). Draft: preview and
   commit raise the candidate in the live stored history; the snapshot fixes
   only candidate order.
4. Hidden-tab reveal for a secondary seat: holds (layout reads the primary
   seat, `src/wm/wm.lisp:132-135`). Draft: reveal applies to the primary
   seat; a secondary seat's preview moves focus only.

User rule from this exchange: no test may depend on the default config
(memory saved; DEC-059 annotated; existing violations → IMP-036).
- inq-stop-order disposed at rev 29 → DEC-062 (stop always two-phase). User
  chose B. DEC-056 annotated.

## Drafting (2026-12-04, fresh context)

- Run advanced to drafting (rev 32); agent drafting-ready (rev 33); nine
  sections declared and materialised (rev 34–35); 21 design-target
  selectors recorded and draft.selectors discharged (rev 36). Forward to
  reviewing is ready, not applied: waiting on the user's read.
- Harness restart for DEC-062: already exists (`keymap-survives-restart`,
  t/bindings.lisp:83-99). sec-08 splits `call-with-session` so a test
  keeps `*session-directory*` across two orrery runs.
- Verified: `manage_dirty` inside a manage sequence starts another after
  it (river 0.5.2 XML:199-204; identical text at HEAD). Two-phase stop
  relies on it.
- Drafting-level choices (agent-proposed, flagged to the user): defkeymap
  `(name &key exit cancel eat)`; default exit one-shot; `*cancel-keys*`
  holds parsed keys; `stopping` phase NIL/:leaving/:stopped with
  `leave-every-mode` after the whole mailbox; enter-keymap/leave-keymap
  are plain WM-thread commands (no session wrappers); `run-target` loses
  KEY; `gesture` helper with `press` built on it.
- Deviation to surface: DEC-062 named "a pure test of the stop sequence";
  the draft covers it with a hand-built `leave-every-mode` test plus the
  headless stop-while-eating test, not a pure function.
- Scope note: changing root Super+Tab breaks `default-keys` and the key
  count in t/commands.lisp; the draft rewrites those two (IMP-036 rule);
  the other IMP-036 violations stay there.

## Review pass RV-023 (2026-12-04)

- Run in reviewing (rev 37). review.scope, review.selectors discharged.
- Own pass F-1..F-3; Codex pass F-4..F-10 (started before mine, so F-8
  overlaps F-1). All integrated at rev 42-43; F-4..F-10 await Codex's
  verify. F-1 reopened and re-disposed aligned: its premise was false.
- Verified in river 0.5.2: queued keyboard input is held while a manage
  sequence is due (Seat.zig:479-505); bound press, eaten key and watched
  modifier change each schedule one. Research X1 is wrong; DEC-056's X1
  consequence gets a note at reconcile (added to sec-09's records).
- F-4 ruling (user, "stop anyway"): if the stop-time cancel itself fails,
  the stop proceeds (unwind-protect in leave-for-stop); bounded cost is one
  key eaten once. Gating stop on the cancel was rejected: a deterministic
  fault would make stop never succeed. Departs from Codex's prescription;
  recorded on F-4 by amend.
- Codex verify rounds (rev 46-52): F-4 contested twice, then verified
  (leave-for-stop contains cleanup errors with run-contained; non-proxy
  fault seam; river's finished observed); F-8 verified after the DEC-056
  note. F-9, F-10 stay answered: control route, their criteria go into
  phase exit criteria at /plan. Pass concluded by the raiser.
- review.passes: no further design pass is needed. The pass covered every
  section; all blockers and majors are verified. What remains open is
  empirical, not reviewable on paper: ASM-001 (wtype -m yields
  modifiers_update) and ASM-002 (generated bindings-seat names), both
  settled by the first build and headless run, and F-9/F-10's controls,
  which /plan must carry as phase criteria. A further pass would only
  re-probe the stop path (sec-07), now verified twice by the raiser.

## Planning (2026-12-04)

- Design locked (run rev 56); slice → plan.
- Premise re-grep at /plan: every orrery path and symbol resolves. Four
  river 0.5.2 line cites in design.md are wrong (substance holds; fix at
  reconcile): sec-03 `KeyboardGroup.zig:406-421` → 433-440 (mods_update);
  sec-04 `Seat.zig:804` → 807, `Seat.zig:933-965` → ~940-969,
  `KeyboardGroup.zig:339-343` → 354-357 (eaten key). DEC-056's note
  corrected now.
- Commitment ledger: 203 rows (195 proportionate, 7 deferred to
  reconcile/close, 1 weak: C-81, no test drives river's event order
  within one sequence).
- Plan reviews RV-024 (commitments, 6 findings) and RV-025 (sequencing,
  5 findings): all integrated, all verified, both concluded. PHASE-04
  split; PHASE-07 added. Execution order is plan.toml array order:
  01, 02, 03, 04, 07, 05, 06. Superseded criteria keep their ids
  (PHASE-04 EX-7..10; VT-3, VT-4 waived).
- For phase-plan: unit tests that call manage on make-test-wm's stand-in
  manager/xkb-bindings must record every request manage sends
  (RV-025 F-2 verify note).
- Design gaps closed in criteria, not design: defkeymap options test,
  reap order, watch-on-change; shipped Super+Tab/Super+Escape by VA
  (PHASE-06/VA-1); one-keyboard-group limit documented in
  modifiers-changed's docstring; facade names chosen in PHASE-06.
- Reconcile list: four stale river cites (above); sec-04 manage order
  omits leave-for-stop (sec-07 authoritative); t/mode.lisp vs
  t/modes.lisp names are easily confused.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-04 · ready (design locked run rev 56; plan 7 phases; RV-023/024/025 concluded) · 93ea9eee

### Produced
- design run: 11 inquiries disposed → DEC-052..DEC-062 (DEC-054 amended:
  Ctrl+g; DEC-055, DEC-056, DEC-059 annotated after the Codex warm-up)
- design.md: nine sections (sec-01..sec-09), materialised rev 45; 23
  design-target selectors; no code
- RV-023 (design review pass): F-1..F-3 verified; F-4..F-10 answered
- slice-006.md scope aligned with DEC-052..062 (review.scope)
- research/research.md (gitignored runtime evidence; raw/ threads)
- minted: RSK-005 — stuck key-eating mode; IMP-036 — tests independent of
  default config; ASM-001, ASM-002 (below)
- IMP-002 resolved (fulfilled by SL-002)

### Learned
- mem.fact.river.input-held-while-manage-due — river holds queued input
  while a manage sequence is due; research X1 refuted (RV-023 F-8)
- mem.fact.river.xkb-seat-eat-flag — eat flag semantics; stop drops a
  buffered cancel
- user rule: no test depends on the default config (Claude memory
  tests-independent-of-default-config; IMP-036)
- linking a record to the slice moves the governance edges and invalidates
  governance-confirmed; relate assumptions by citation, not link
- user ruling on RV-023 F-4: stop proceeds even if the stop-time cancel
  fails (§ Review pass RV-023 above)

### Open
- next: charter B, PHASE-03 (PHASE-01 3f31c315+d27dc001, PHASE-02 c39594ee done; order 03, 04, 07, 05, 06)
- reconcile: defkeymap takes `(:release …)` literally (design says :exit is evaluated); pending-switch BOA makes EX-4's slot defaults unused
- ASM-001 (PHASE-07/EX-4) and ASM-002 (PHASE-04/EX-1): settle empirically;
  failure → /consult
- reconcile list in § Planning (stale river cites, sec-04 manage order)
- DEC-060 — governance owed at reconcile (PRD-001, PRD-002 revisions;
  SL-002 DEC-004/005/010 notes) and IMP-006 at close

## Implementation run (2026-12-05, /super-orchestrator seat)

Plan of record: `orchestration.md` (gate 0, worker table, standing facts,
per-phase pattern, charters A–E, tripwires). Its § Standing facts bind
every charter; this section adds only what preflight learned.

- **Gate 0 met.** `doctrine slice status 5`: 12/12 phases; PHASE-11
  completed with VH-1 passed (commit b7a0ed5). Only SL-005's /audit is left.
  SL-005's audit may run during this run: never touch `.doctrine/slice/005/*`.
- **Workers:** Anthropic only (user). No quotient pi; the quotient probe was
  skipped. Sub-orchestrators (Opus) spawn `capsule-worker` with a `model`
  override, one at a time, each with a stated reason. "Sonnet for ledger
  work, Opus for brains."
- **Baseline (PHASE-01/EN-1), host:** `direnv exec . just gate`: 2884/2884
  checks, lint 0 warnings, 3.1 s (fasls warm). `direnv exec . just
  integration`: 288/288, 21.4 s. The `WARNING:` lines in the gate log come
  from dependency loads (cl-wayland-client redefinitions, closure/cxml), not
  from orrery.
- **Foreign dirty paths at start:** `AGENTS.md` (user's; leave it).
- **Preflight warnings:** background tasks are enabled (spawns notify
  asynchronously). Permission mode is auto. Spawn depth is unset (≥ 2).
- **User ruling, RV-023 F-4 (2026-12-04):** stop proceeds even if the
  stop-time cancel fails. Never gate stop on the cancel.

### Gate 0 plan refresh (Sonnet grep, seat rulings)

Tree at b7a0ed5. Each item is logged in § Autonomy log.

1. `requests-sent` is at `t/fixtures.lisp:107`, with the signature
   `(functions thunk &key results signals)`. FUNCTIONS is an alist of
   `(KEYWORD . SYMBOL)` built on `call-with-definitions`
   (`t/tree-literal.lisp:84`; `with-rule-functions` is at :100). Request
   alists such as `*render-requests*` sit beside it. **Ruling:** PHASE-04/EX-6
   adds `*xkb-requests*` there; there is no `t/requests.lisp` and no asd
   entry. PHASE-04/VT-2: `test_file = "t/fixtures.lisp"` and keywords
   `["defun requests-sent", "call-with-definitions", "*xkb-requests*"]`.
   Charter C edits plan.toml (keep the ids; reword the text).
2. There are two observers in `t/headless.lisp`. The event `observer`
   (defstruct :254, `*observer*`, `call-observing`, `with-observer`, with
   `:after` methods on dimensions and manage-start) and SL-005's
   `request-observer` (:385, `with-request-observer` :480, which wraps
   request functions). **Ruling:** PHASE-07 and PHASE-05 extend the event
   `observer` with the slots `modifiers` (newest first) and `finished`, and
   readers `observer-modifiers` and `observer-finished`. Each gets an
   `:after` method using `call-observing`. Don't build a third observer.
   xkb requests can be observed through `with-request-observer` for free.
   PHASE-07/EX-1 and PHASE-05/EX-6 text gets reworded at their charters.
3. `manage` (`src/wm/wm.lisp:97-105`) and `end-session` (:88-95) are
   unchanged by SL-005. SL-005's chrome steps live in `render` and inside
   `reap-closed-windows`, not in `manage`'s step list. **Ruling: no conflict**
   with design § Stopping's form. **Open for charter D (PHASE-05):** `render`
   has no stopping guard and now creates chrome surfaces. Does river send
   `render_start` after `stop`? If it does, chrome requests after `stop` are
   an ISS-005-class tripwire. Settle it with evidence. A render guard on the
   stop phase would be an in-envelope fix if needed; log it.
4. `make-test-wm` (`t/fixtures.lisp:25`) has the same keywords as before.
   The `wm` class already has the `:manager` and `:xkb-bindings` initargs.
   **Ruling:** PHASE-04/EX-12 adds keyword defaults that pass both. Folding
   `chrome-test-wm` (`t/chrome-applier.lisp:165`) into it is an allowed
   adjacent refactor.
5. Style: `run-suite` runs with the zero style, and `just
   style-independence` (justfile:26) reruns with a non-zero style. No SL-006
   test needs chrome. **Ruling:** headless rows assert focus and recorded
   text, never sizes. `with-saved-global` (`t/headless.lisp:60`) is new:
   PHASE-07's `with-saved-values` builds on it.
6. Premise grep: about 20 path and line cites checked, 9 stale. All
   missing symbols are planned new names. Stale design cites, **deferred to
   reconcile** (the locked design is not edited): wm.lisp:77-83 → 88-105;
   106-110 → adopt-window :126; 132-135 → plan-inputs :154;
   t/arrangement.lisp:166-184 → `inject-keymap-failure` :224;
   t/headless.lisp:380 → `skipped-errors` :600; t/headless.lisp:249 →
   observer :254.
   Helper locations now: `run-command` fixtures:49, `make-focused-seat`
   fixtures:54, `tree-of` tree-literal:28, `with-session` headless:100,
   `with-skipped-wm-errors` headless:589, `with-saved-root-keymap`
   headless:69, `seat-holding` t/seat.lisp:160.
7. Other: SL-005 did not touch seat.lisp, bindings.lisp or keymaps.lisp.
   asd unit tests are serial; place new test files after keymap and
   focus-history; `t/modes.lisp` goes in `orrery/integration` with
   `:depends-on ("headless")`. src/wm module order: paint, cell, wm,
   chrome, seat, bindings; `src/wm/mode.lisp` goes after seat.
   `*facade-exports*` is at `t/layers.lisp:197`. The `mailbox item ~S
   failed` text is still at `src/model/mailbox.lisp:26`.

## Autonomy log

One line per envelope decision: phase · what · why · tier.

- gate0 · PHASE-04/EX-6, VT-2 retarget to `t/fixtures.lisp` + `*xkb-requests*` · SL-005 PHASE-12 already moved `requests-sent` · decided
- gate0 · PHASE-07/EX-1, PHASE-05/EX-6 extend the event `observer`, not the request observer · reader names fit it; one observer per concern · decided
- gate0 · no manage-order conflict with SL-005 · chrome is in render and reap, not manage · decided
- gate0 · render-after-stop question handed to charter D · possible ISS-005-class exposure · deferred (to PHASE-05)
- gate0 · `make-test-wm` gains `:manager`/`:xkb-bindings`; may absorb `chrome-test-wm` · EX-12; DRY · decided
- gate0 · nine stale design line cites · locked design; reconcile owns it · deferred (reconcile)
- PHASE-01 · D1-D7 ruled as proposed (sheet); `invalid-exit-rule` condition and reader added to orrery.model exports · precise `signals` in tests, mirrors invalid-key · decided
- PHASE-01 · defkeymap takes a `(:release NAME…)` :exit literally and evaluates any other form · the design's example is unquoted, yet it says :exit is evaluated · decided (design clarification, for reconcile)
- PHASE-01 · `empty-keymap` takes `&key exit cancel-p eats-p` (EXIT is a designator) so L4 defkeymap does not reach the private `%make-keymap` · first green used `orrery.model::%make-keymap` from orrery.session · decided
- PHASE-01 · `lookup` and `keymap-options` test helpers moved to t/fixtures.lisp · shared by keymap and session tests · decided
- PHASE-01 · two commits (3f31c315, d27dc001), delta recorded as the range · VT-1's `keymap-held` keyword was lost in the refactor; one test was added after green · decided
- PHASE-02 · D1-D8 ruled as proposed; D5: effective-history returns HISTORY eq when the candidate is absent · forget-window keeps the snapshot and the history in step from PHASE-03 · decided
- PHASE-02 · the design's BOA `%make-pending-switch (snapshot position)` leaves EX-4's slot defaults unused; struct kept as the design writes it · locked design · deferred (reconcile)
- PHASE-02 · `test-keymap` moved from t/seat.lisp to t/fixtures.lisp; t/mode.lisp's duplicate deleted · DRY · decided
- PHASE-03 · sheet D1-D12 ruled as drafted (Sonnet draft), D2 amended: `leave-mode` is a no-op whenever `seat-mode-keymap` is NIL (root or removed); `enter-mode` does nothing on a removed seat · a queued modifiers/unbound message after removal must not revive the seat (design silent) · decided (design clarification, for reconcile)
- PHASE-03 · D13: seat removal is one L2 function `mark-seat-removed` (removed-p, keymap NIL, switch NIL); `river-seat-v1-removed` calls it · one writer for removal; EX-5's river.lisp is `src/river/river.lisp` · decided
- PHASE-03 · VA-1's write list read as enter-mode, leave-mode, removal, plus `step-switch` and `forget-window` for the switch slot · EX-4 and EX-5 mandate those writes · decided (plan wording, for reconcile)
- PHASE-03 · `fresh-visible-p` and `warnings-from` move to t/fixtures.lisp · seat tests load before commands and cell · decided
- PHASE-03 · added `step-switch-moves-candidate` (not mandated) · EX-4's step-switch had no test · decided
- PHASE-03 · Opus review F1: `enter-mode` of `*root-keymap*` is an exit and calls `leave-mode` (discard) · it stranded a pending switch at root (DEC-058) · decided (design clarification, for reconcile)
- PHASE-03 · review F2/F3/F6 accepted (discard on every non-release exit and commit from the live history pinned by test; tests call `mark-seat-removed`); F5: `run-target` export dropped, slot readers moved to the test-hooks group · test strength, DRY · decided
- PHASE-03 · review F4 (wrap case at L2) and F7 (one direct `fresh-plan` call) declined · L1 `switch-forget-cases` pins wrap; VT-2 mandates `fresh-plan` in t/seat.lisp · decided
- PHASE-03 · DEC-058 text says the effective history is the snapshot raised; design and code use the live stored history · drift between an accepted decision and the locked design · deferred (reconcile)
- PHASE-04 · ASM-002 validated before any code: seven generated names external and fbound; headless river binds river_xkb_bindings_v1 at v3 · EX-1 · decided
- PHASE-04 · gate 0 rulings applied to plan.toml: EX-6 and VT-2 reworded to t/fixtures.lisp + `*xkb-requests*`; PHASE-07/EX-1 reworded to the event observer's `modifiers` slot · seat ruling · decided
- PHASE-04 · sheet D1-D11 ruled as drafted; D1 amended (the applier writes each slot before its request, so PHASE-05's cancel-eating clears the flag before it sends); D5 corrected (get_seat lambda list is `(object id seat)`) · design § Stopping :690-692; generated code · decided
- PHASE-04 · known-follows-watch row 4 looked up the cancel key as "F12"; fixed to "Super+F12" by the orchestrator · keymap-with-cancel-keys ORs held bits (DEC-054); a test defect, not a code one · decided
- PHASE-04 · Opus review F-1..F-6 accepted: the bindings-seat is stored before get_seat is sent (a failed send can never cause a second get_seat); applier docstring says callers must not clear eating-p first; three failed-send tests; `kinds` moved to t/fixtures.lisp and used in chrome-applier and cell tests; docstring and blank-line nits · protocol safety; DRY · decided
- PHASE-04 · for charter D: cancel-eating must call `(apply-xkb-state seat (seat-watched seat) nil)`, not clear eating-p and then call the applier (that sends no cancel); design :690-692's wording reads the other way · review F-2 · deferred (PHASE-05; design wording to reconcile)
- PHASE-07 · sheet D1-D11 ruled as drafted; D4 amended to the plan's shape `(with-saved-values (names…) body)` (the body sets with setf) · plan EX-1 is the authority over the proposed (symbol form) pairs · decided
- PHASE-07 · PHASE-04 defect fixed here: modifiers_update's bitfield arrives as (bits . keywords); the handler passed the cons, so modifiers-changed failed (contained). Handler now passes (car new); the unit handler test feeds the generated unmarshaller's output · in-scope defect of this slice's EX-5; found by the ASM-001 row · decided
- PHASE-07 · `test-cancel-keys` (t/fixtures.lisp) is the one F12/Ctrl+F12 list for unit and headless tests · DRY · decided
- PHASE-07 · Opus review F-1..F-7 accepted: ASM-001 row records the mode actually entered (record-mode); cancel-keys' Ctrl+F12 pass binds bare F12 in the mode with exact mark counts; unbound-key-eaten asserts river's ate_unbound_key count (observer-eaten-count) before the absence; await-binding readiness for the control; docstring nits; with-saved-style on with-saved-values · each closed a false-pass path (mutants M6-M8) · decided
- PHASE-07 · review F-8: `stop` joins the WM thread with a 5 s timeout, so on timeout with-saved-values could restore while the thread runs · pre-existing, not this slice's · noted only
- PHASE-07 · ate_unbound_key / modifiers_update observer `:after` methods plus `record-mode` give PHASE-05/06 headless rows a precise witness; PHASE-05/EX-6's `finished` slot goes on the same observer · gate 0 item 2 · decided
- PHASE-05 · render-after-stop settled: no render guard. River 0.5.2 (WindowManager.zig :137-171, :344-348, :416-440; the dev env's river is 0.5.2) nulls wm.object on `stop`, so manage_start and render_start are never sent after it. Headless stop rows assert, with the request observer, that nothing but the closing manage_finish and teardown destructors follows `stop` · seat ruling 2 · decided
- PHASE-05 · cancel-eating calls `(apply-xkb-state seat (seat-watched seat) nil)` and does not pre-clear eating-p; the applier clears it before sending · seat ruling 1; design :690-692 wording · decided (wording deferred to reconcile)
- PHASE-05 · EX-6 reworded: the event observer (not the request observer) gets a finished slot; ids kept · charter C carry-over · decided
- PHASE-05 · sheet D1-D16 ruled; D1 `cancel-eating` in bindings.lisp beside apply-xkb-state (design's code-impact table says wm.lisp); D10 helpers in t/headless.lisp, not t/modes.lisp · cohesion · decided (D1 for reconcile)
- PHASE-05 · in the first stop sequence an on-release eating mode still gets `modifiers_watch` 0 from reconcile-xkb-seats; the design says reconcile "sends nothing" · design wording covers eat requests only · deferred (reconcile)
- PHASE-05 · after `stop` the observed requests are manage_finish, river-output-v1-destroy (the existing output-removed handler answers river's output.removed), wl-shm-release, river-xkb-bindings-v1-destroy, river-window-manager-v1-destroy; accepted: destructors on objects river already made inert, no render_start after stop · protocol-legal teardown; D12 named only run's teardown · decided
- PHASE-05 · Opus review F-1 (major) accepted: stop tests had no window, so focus/arrange after stop (mutant M-F) passed all four; unit stop tests now adopt and focus a window, row 1 opens a recording window; M-F now fails three of four (row 3 has no window) · ISS-005 test strength · decided
- PHASE-05 · review F-3 accepted, reversing sheet D8: cancel-eating contains each seat, so one failed send cannot leave other armed seats to reconcile behind the ordinary steps · design § Stopping "the cancel must not depend on the ordinary steps" · decided (design clarification, for reconcile)
- PHASE-05 · review F-2, F-4, F-5, F-6, F-7, F-9 accepted (teardown allow-list; row 3 asserts the cancel was attempted on NOT-A-PROXY; await-wm-thread-end and one interface list shared; docstring; named leave-for-stop steps; redundant seat replaced by the two-seat failure case) · test strength, DRY · decided
- PHASE-05 · mutant M-C redefined after F-3 to the uncontained cancel loop plus leave-for-stop without run-contained (the old M-C no longer reached row 3) · EX-7's control "leave-for-stop passing the error on" keeps its meaning · decided
- PHASE-05 · review F-8: EX-2 and design :690-692 read as cancel-eating clearing eating-p; the design's stop row cites t/arrangement.lisp:166 for inject-keymap-failure (now t/headless.lisp) · locked design · deferred (reconcile)
- PHASE-05 · review observations outside the phase: request-manage from other threads after stop; end-by-river sends stop bypassing end-session · pre-existing · deferred (RSK-008)
- PHASE-05 · stop-with-cancel-failing has no window, so M-F does not reach it; the unit rows and row 1 cover M-F · cost/benefit · noted only
- PHASE-06 · sheet D1-D7, D9, D10, D12 ruled as drafted (Sonnet draft): headless switcher rows bind Super+Tab to a test wrapper (switch-window then record-mode, trait via with-entered-keymap) and set `*switcher-keymap*` to a test defkeymap through with-saved-values; test keymaps built with defkeymap so `:eat nil` has a real use · entry witness against a dropped first Tab; VT-2 keyword · decided
- PHASE-06 · D8 amended: the key-count test becomes `default-table-names-commands` (the design's table, 35 rows, built into its own keymap; targets fbound or bound) · EX-4: no read of `*root-keymap*` · decided
- PHASE-06 · D11: README.md's Tab line updated with the root defaults (outside the declared file set) · user-facing default changed · decided; user assented 2026-12-05 ("readme: agreed, keep it")
- PHASE-06 · Opus review F-1..F-7 and a README nit accepted: commit rows accept a fast-tap commit inside switch-window as entry (cancel row keeps the strict check, which alone catches M6); the table test checks `boundp` only (reverses my D8 wording: design says no test reads the shipped keymaps); progv → let; new unit `switch-window-fast-tap-toggles` (C-104; red against leave-mode ignoring :commit); switch-previous docstring; `spawn-recording-windows` moved to t/headless.lisp; await-binding before the last passthrough press · spurious-failure risk, design rule, DRY · decided
- PHASE-06 · review F-6 partial: t/bindings.lisp's inline spawn loop has a different shape (no focus wait, multiple-value-list) and stays · not the same helper · decided
- PHASE-06 · design § Verification cites t/bindings.lisp:249 and t/commands.lisp:533-538 (now `default-table-names-commands`); commands.lisp's "placeholder" comment removed · stale cites, locked design · deferred (reconcile)

## PHASE-01 verification (2026-12-05, charter A)

Commits 3f31c315 (feature) and d27dc001 (test fix-up); delta recorded
3f31c315~..d27dc001. Gates were re-run by the sub-orchestrator:
`direnv exec . just test` 2940/2940, `just lint` 0 warnings, `just
integration` 288/288. `doctrine slice verify-vt 6`: PHASE-01 VT-1 and
VT-2 PASS. The phase sheet records each new test red before green (16
tests). The exception is `empty-keymap-options-from-designator`, which was
added after green for a VT keyword. Workers: one Sonnet capsule-worker
drafted the sheets for both phases; a second wrote the red tests, green
and refactor, and needed two corrective passes (cross-layer private
constructor; a dropped VT keyword). No Opus.

## PHASE-02 verification (2026-12-05, charter A)

Commit c39594ee; delta recorded with `--commit`. Gates were re-run by the
sub-orchestrator: `just test` 3000/3000, `just lint` 0 warnings, `just
integration` 288/288. All 12 new test names appear in the output. `doctrine
slice verify-vt 6`: PHASE-01 VT-1/VT-2 and PHASE-02 VT-1/VT-2 PASS. VA-1:
the `entered-keymap` docstring states DEC-061, and neither new file names a
package above orrery.model. The phase sheet records red before green for
all 12 tests. Worker: the same Sonnet capsule-worker; its red tests were
accepted with one DRY fix (a duplicate keymap helper). No Opus.


## PHASE-03 verification (2026-12-05, charter B)

Commit f14962a9; delta recorded with `--commit`. Gates re-run by the
sub-orchestrator: `just gate` 3132/3132, lint 0 warnings; `just
integration` 288/288 (existing headless binding tests pass through
`seat-active-keymap` at root). `doctrine slice verify-vt 6`: PHASE-01
VT-1/2, PHASE-02 VT-1/2 and PHASE-03 VT-1..VT-5 PASS. All new test names
seen in the output: the 14 EX-6 names, `preview-while-pending`,
`secondary-seat-preview-moves-focus-only`, plus `step-switch-moves-candidate`
and `enter-root-keymap-leaves-mode` (review F1). EX-9 fixture move ran first
and stayed green (3004/3004) before any mode code. The phase sheet records
each new test red before green.

- **VA-2 / RV-023 F-10 (EX-7):** commit-only mutant, `(setf fdefinition)`
  of `orrery.wm::seat-focus-history` to read only the stored history, in
  `unwind-protect`: `preview-while-pending` FAILED (3 of 8 checks),
  `secondary-seat-preview-moves-focus-only` FAILED (1 of 4). Restored:
  `preview-while-pending` passes 8/8.
- **Review-fix mutants (Sonnet, fdefinition swaps):** `leave-mode` always
  committing fails `one-shot-leaves-before-command` and
  `unbound-key-ends-one-shot-only`; `enter-mode` committing before a replace
  fails `keymap-target-enters-mode` and `release-ends-mode-and-commits`;
  committing from the snapshot instead of the live history fails
  `release-ends-mode-and-commits` (3 checks).
- **VA-1:** `run-target` is the design's form, two arguments. `:commit t`
  only at `src/wm/mode.lisp` enter-mode's immediate leave and
  modifiers-changed. Keymap slot writers: enter-mode, leave-mode,
  mark-seat-removed; switch slot adds step-switch and forget-window (EX-4,
  EX-5). Gap-3 docstring present in `modifiers-changed`. `*cancel-keys*`
  defaults to Escape and Ctrl+g (read, not tested).
- **Workers:** Sonnet capsule-worker drafted the sheet; a second Sonnet
  capsule-worker wrote fixtures, red tests, green, refactor and the review
  fixes (no misses; green passed first run). Fresh Opus review: 7 findings,
  no blocker or major; F1-F3, F5 (partly), F6 accepted and fixed; F4, F7
  declined (§ Autonomy log).
- **For charter C:** PHASE-04 owns `seat-eating-p` and `seat-xkb-seat`
  exports (slots exist, unexported). `seat-switch`, `seat-modifiers`,
  `seat-watched`, `seat-known` are exported in orrery.wm's test-hooks group;
  `reconcile-xkb-seats` writes `watched` and `known` inside orrery.wm.
  `t/commands.lisp`'s key-count test still reads the shipped `*root-keymap*`
  (PHASE-06/EX-4 rewrites it).

## PHASE-04 verification (2026-12-05, charter C)

Commit da0db45d. Gates re-run by the sub-orchestrator: `just gate`
3192/3192, lint 0 warnings; `just integration` 288/288 (every headless
session now makes one bindings-seat per seat at its first manage; no lost
connection). All new test names seen in the output: the six EX-6 names,
`manage-runs-xkb-seats-between-bindings-and-reap`, `failed-get-seat-not-resent`,
`failed-cancel-not-resent`, `failed-watch-not-resent`. `doctrine slice
verify-vt 6`: PHASE-01..03 VTs PASS; PHASE-04 VT-1, VT-2, VT-5 PASS
(VT-3/VT-4 waived, superseded by PHASE-07).

- **EX-1 / ASM-002:** validated (`doctrine show ASM-002`). Names checked in
  the loaded image; bound version 3 read on the WM thread in a headless
  session.
- **VA-1:** `manage` order in `src/wm/wm.lisp` is mailbox, reap closed,
  adopt, reconcile-bindings, reconcile-xkb-seats, reap removed seats,
  arrange, send-focus, inside the stop guard.
- **Red before green:** the phase sheet records each of the seven first
  tests red (reconcile-xkb-seats undefined; handlers posting nothing; reap
  and manage missing the step). `failed-get-seat-not-resent` was red before
  review F-1. `failed-cancel-not-resent` and `failed-watch-not-resent` passed
  first. Each failed against a mutant of `apply-xkb-state` that writes slots
  after sending (setf fdefinition, restored in unwind-protect).
- **Workers:** one Sonnet capsule-worker drafted the sheet. A second Sonnet
  capsule-worker wrote the fixtures and red tests; one defect, a wrong cancel-key
  spelling, surfaced at green. An Opus capsule-worker did green and the review
  fixes. A fresh Opus capsule-worker reviewed and found six items, no blocker or
  major; all were accepted (§ Autonomy log).

## PHASE-07 verification (2026-12-05, charter C)

Commit 7c12ee3a; delta recorded with `--commit`. Gates re-run by the
sub-orchestrator: `just gate` 3192/3192, lint 0 warnings; `just integration`
326/326 (288 before; two worker runs and one orchestrator run, no flake).
New names seen in the output: `gesture-arguments-build-one-wtype-run`,
`prefix-key`, `cancel-keys`, `unbound-key-eaten`, `wtype-modifiers-update`,
`wtype-modifiers-update-control`. `doctrine slice verify-vt 6`: PHASE-01..04
VTs PASS (PHASE-04 VT-3/4 waived); PHASE-07 VT-1, VT-2 PASS.

- **ASM-001 / EX-4:** validated (`doctrine show ASM-001`). With Super watched,
  one wtype run (-M logo -k x -m logo) yields Super down then up, recorded
  `(0 64)` newest first; the release ends the entered on-release mode. The
  control (nothing watched) records no update.
- **VA-1:** no headless test let-binds `*cancel-keys*` (grep of t/modes.lisp,
  t/headless.lisp, t/bindings.lisp, t/shutdown.lisp: none).
- **VA-2, negative controls against mutants** (`.doctrine/state/slice/006/
  phase07-mutants.lisp`, setf fdefinition restored in unwind-protect, run by
  the sub-orchestrator; each FAILED, all unmutated PASS):
  M1 `leaves-on-command-p` → nil: prefix-key. M2 `leave-keymap` no-op:
  cancel-keys. M3 ensure-next-key-eaten no-op: unbound-key-eaten. M4
  modifiers-watch no-op and M4b `modifiers-changed` no-op:
  wtype-modifiers-update. M5 `watched-modifiers` → 64:
  wtype-modifiers-update-control. Review mutants: M6 `enter-keymap` no-op:
  wtype-modifiers-update. M7 Ctrl dropped from the gesture: cancel-keys. M8
  `u` dropped from the gesture: unbound-key-eaten.
- **Red before green:** `gesture-arguments-build-one-wtype-run` was red with the
  function undefined. The five headless rows test code that landed in PHASE-04,
  so their red is the mutant run above. The changed `xkb-seat-handlers-only-post`
  was red against the old handler with `(64 :MOD4)` not EQL 64.
- **Workers:** a Sonnet capsule-worker drafted the sheet. One Opus
  capsule-worker wrote the harness and tests, the handler fix and the
  review fixes. It stopped correctly at the src defect and asked for a
  ruling. A fresh Opus capsule-worker reviewed and found one major issue,
  F-1, a false pass in the ASM-001 row, and six minor issues. All were
  accepted (§ Autonomy log).
- **Memory:** mem.fact.wayland.bitfield-event-args-are-conses.

## PHASE-05 verification (2026-12-05, charter D)

Commit 8749a915. Gates re-run by the sub-orchestrator after the review fixes:
`just gate` 3235/3235, lint 0 warnings; `just integration` 355/355 twice (326
before PHASE-05; 353 before review fixes, also twice; no flake in five runs
counting the worker's). `doctrine slice verify-vt 6`: PHASE-01..05 and 07 VTs
PASS (PHASE-04 VT-3/4 waived); PHASE-06 not started.

- **Render after stop (gate 0 open item):** settled, no guard. River 0.5.2
  (`WindowManager.zig` :137-171 handleDestroy/stop, :344-348 manageStart,
  :416-440 renderStart) nulls `wm.object` at `stop`, so it sends no
  manage_start or render_start afterwards; the dev env runs river 0.5.2. The
  headless rows confirm: no `:render-start` after `stop`, and only the closing
  manage_finish and teardown destructors follow it (`check-quiet-after-stop`,
  explicit allow-list).
- **Red before green:** unit tests red with `cancel-eating`/`wm-stopping`
  undefined and the old one-sequence stop (phase sheet, Red run T2).
  stop-while-eating and stop-while-eating-step-failing red against the old
  source ("k" eaten: river keeps an armed eat across a manager stop).
  stop-with-cancel-failing cannot be red pre-green; its red is M-C.
- **VA-2, mutants** (`.doctrine/state/slice/006/phase05-mutants.lisp`, run by
  the sub-orchestrator; setf fdefinition restored in unwind-protect; every
  unmutated test PASS): M-A one-sequence stop → stop-while-eating FAIL. M-B
  cancel behind reconcile → stop-while-eating-step-failing FAIL. M-C error
  passed on → stop-with-cancel-failing FAIL (finished never arrives, TYPE-ERROR
  skipped). M-D pre-clearing cancel-eating → cancel-eating-only-armed-seats
  FAIL. M-E no re-arm (C-203) → contained-stop-failure FAIL. Sanity: S-1
  cancel-eating no-op passes row 1 (reconcile cancels), S-2 fails row 2. Review
  mutant M-F (focus/arrange after stop; worker-run) fails the two unit stop
  tests and row 1.
- **VA-1:** `stopping-p` gone from src and t; `wm-stopping` touched only in
  end-session, leave-for-stop and manage; no "mailbox item" warning; stop
  docstring and shutdown comment say two sequences; manage matches § Stopping.
- **Workers:** Sonnet drafted the sheet; Sonnet wrote the red unit tests (no
  defect found; one sheet error caught by it, D4's hold-key note). Opus did
  harness, headless rows and green; a fresh Opus reviewed (1 major, 2 minor
  code/test, nits); Opus applied the fixes.

## PHASE-06 verification (2026-12-05, charter E; VH-1 pending)

Commit 2419dde7; delta recorded with `--commit`. Gates re-run by the
sub-orchestrator after the review fixes: `just gate` 3230/3230, lint 0 warnings
(3235 before: the old key-count test's 34-row loop became the table test);
`just integration` 406/406 twice (355 before; 405 twice before review fixes);
`just style-independence` green (3230 unit, 406 integration; no chrome
destructor tripped `with-quiet-stop-checked`, allow-list untouched).
`doctrine slice verify-vt 6`: every VT of PHASE-01..07 PASS (PHASE-04 VT-3/4
waived), PHASE-06 VT-1..4 PASS.

- **Red before green:** unit `gate` with T2 tests and no green: 7 failures,
  each a missing definition or NIL trait (switch-window, switch-next,
  `(entered-keymap 'switch-window)`, the table's two new targets). Lint showed
  6 undefined-function style warnings, cleared by green. The headless rows'
  red is the mutant run. `switch-window-fast-tap-toggles` (review F-4) red
  against leave-mode ignoring :commit.
- **VA-1** (read `src/commands/commands.lisp`): `*switcher-keymap*` `(:release
  "Super")` binding Super+Tab switch-next, Super+Shift+Tab switch-previous, and
  `*passthrough-keymap*` `:exit :sticky :cancel nil :eat nil` binding
  Super+Escape leave-keymap, both before `*root-keymap*`; root Super+Tab →
  switch-window, Super+Escape → `*passthrough-keymap*`, focus-last defined and
  unbound, every other row unchanged (35 keys). Placeholder comment gone.
- **VA-2:** no t/ read of the shipped keymaps or `*cancel-keys*` except the
  trait test (uses are setf through with-saved-values, let, or the trait
  symbol); `default-table-names-commands` checks `boundp` only. src/ has no
  passthrough special case (only commands.lisp and packages.lisp name it); no
  non-goal added.
- **VA-3, mutants** (`.doctrine/state/slice/006/phase06-mutants.lisp`, run by
  the sub-orchestrator before and after the review fixes, both runs identical;
  every unmutated row PASS): M1 step-switch no-op → switcher-commit FAIL,
  switcher-commit-control PASS. M2 leave-mode ignores :commit →
  switcher-commit FAIL. M3 leave-keymap commits → switcher-cancel FAIL. M4
  cancel keys always injected → passthrough FAIL. M5 eat-request always
  ensure → passthrough FAIL. M6 enter-mode no-op → switcher-cancel FAIL (the
  strict entry check).
- **Review (fresh Opus):** 0 blocker/major, 1 minor (F-1 spurious-failure
  risk on a fast-tap commit), 6 nits; all accepted (§ Autonomy log). The
  reviewer also drove the *shipped* keymaps once in a probe (not a test):
  root watches Super, Super Tab Tab release lands on the third window, a tap
  toggles, Super+Escape inside the switcher cancels, passthrough holds one
  binding and toggles.
- **Workers:** Sonnet ×4 (sheet; red unit tests and EX-4 rewrites; green;
  headless rows, green first try, no Opus needed; review fixes). Opus ×1
  (review).

### VH-1 checklist (for the human; EX-8, RSK-005)

Run `just nested` with a physical keyboard and at least three windows
(Super+Return). Record the result here against RSK-005.

1. **Switcher feel:** hold Super, press Tab repeatedly: focus (and a hidden
   tab's visibility) follows each step back through the history;
   Super+Shift+Tab steps forward; wrapping at both ends is unsurprising.
   Release Super: the candidate stays focused and is now most recent.
2. **Fast tap:** a quick Super+Tab tap toggles to the previous window; a
   second tap toggles back.
3. **Cancel in the switcher:** hold Super, Tab, Tab, then Escape (i.e.
   Super+Escape) and release: focus returns to where it started. Repeat with
   Ctrl+g (Super+Ctrl+g). Super+Escape here must not enter passthrough.
4. **Stuck-mode recovery:** enter a mode and leave it with Escape and with
   Ctrl+g (in the switcher these are Super+Escape / Super+Ctrl+g, the held
   Super ORed in); the seat returns to root and root keys work again.
5. **Passthrough toggle:** Super+Escape at root: root keys (e.g.
   Super+Return, Super+arrows) now reach the focused application; Escape and
   Ctrl+g reach it too (no cancel keys, nothing eaten). Super+Escape again
   leaves; root keys work again.
6. **Not covered by automation:** real keyboard timing (key repeat while
   holding Tab; Super released before Tab under fast typing), a second
   keyboard or seat, a window closing while the switcher is open, and that
   stopping orrery (e.g. `(orrery:stop)` from the REPL) while holding Super in
   the switcher leaves the nested river's keyboard working.


### VH-1 result (2026-12-05, user; RSK-005)

**Passed**, on the user's reply "VH pass", run under `just nested` with a
physical keyboard.

- Confirmed: switcher feel (1), fast tap (2), cancel with Super+Ctrl+g (3),
  stuck-mode recovery with Ctrl+g (4). These cover VH-1's text: switcher feel,
  fast tap, stuck-mode recovery.
- Not testable in this setup: every Super+Escape check — cancel in the
  switcher (3), leaving a mode (4), and the passthrough toggle (5). The host
  WM (Umbriel) binds Super+Escape to its own passthrough, which must be on for
  the nested river to get keys at all, so Super+Escape never reaches orrery.
  The headless tests cover these paths (PHASE-06 VA-3 mutants M3, M4, M5) but
  no human has felt them. To close the gap: rebind passthrough to an unclaimed
  key at the REPL, or run orrery as the top-level WM.
- Step 6 edge cases were not reported.
