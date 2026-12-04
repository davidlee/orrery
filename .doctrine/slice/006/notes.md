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
fresh-as-of: 2026-12-04 · design reviewing (run dr-01a240a6… rev 45; RV-023 stale, F-4..F-10 answered, awaiting Codex verify) · 49898717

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
- RV-023 F-4..F-10: Codex (raiser) to verify or contest; then raiser
  re-concludes the pass (ledger reports it stale against current content)
- runbook review.passes: notes statement after the last pass
- section-reviewed (user) for sec-01..sec-09; review-disposed;
  design-accepted; then the Locked exit (/design residue)
- ASM-001 — wtype -m yields modifiers_update (first headless run)
- ASM-002 — generated bindings-seat names (after a build)
- DEC-060 — governance owed at reconcile (PRD-001, PRD-002 revisions;
  SL-002 DEC-004/005/010 notes, plus a DEC-056 note on X1) and IMP-006 at
  close
