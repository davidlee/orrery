# SL-052 notes

## Design inquiry: rulings so far (to become DEC records when each inquiry settles)

### inq-1 — recognition

- Direction (user, 2026-12-23): pid descent at adoption; else, while a token
  claim is pending, hold the window as an orphan (configured, hidden) until
  xdg-activation delivers the spawn's token or a deadline passes, then place it
  normally; `:match` as escape hatch. Fork river to forward activation; patch
  must be easy to maintain indefinitely (upstream will not take it).
- (a) (user, 2026-12-23, "yes"): a pending token claim holds every new window
  that pid descent did not match. An app-id hint to `spawn` is optional and
  only narrows the hold.
- (b) (user, 2026-12-23, "yes"): the hold deadline is 0.5 s, in an exported
  variable `*activation-wait*`; STD-001 row in the perturbation run.
- (c) (user, 2026-12-24, "yes"): a token-matched window goes to the context
  current at spawn (recorded on the claim), focused only if that context is
  still current; a deadline-released window is adopted as normal at release
  (current context, normal focus rule).
- (d) (user, 2026-12-24, "yes"): `spawn` with no keywords is unchanged (no
  claim, token or hold). With a keyword it mints a token before launch, sets
  `XDG_ACTIVATION_TOKEN` in the child's env, and makes one claim. Adoption
  test: the caller's `:match` if given, else pid descent; pass → tag and
  place now; fail → hold for the token. No token-disabling `:match`.

### inq-2 — the claim

- (a) (user, 2026-12-24, "yep"): `context` stays required and means where
  the window goes (the pad, or the context current at spawn); `box` becomes
  optional (NIL = `place-in-context` into `context`, focused only if it is
  current); new slots `attributes` (validated at spawn, DEC-172; written at
  match, before placement) and `token` (or NIL). Pads keep app-id matching.
- (b) (user, 2026-12-24, "I think so"): held windows are WM state, a list
  of (window, deadline) written only by `claims.lisp`; a held window is
  adopted but unplaced (an orphan). A pure function decides releases at each
  manage sequence; one that something else attached meanwhile is dropped.
  Wake: one SBCL one-shot timer per hold (`:thread t`) that only calls
  `send-manage-request`. Not generalising the ticker, on the user's
  condition: comments at both self-wake sites (the timer and
  `src/session/ticker.lisp`) name each other and say to unify them into one
  wake service when a third case appears.

### inq-3 — spawn's interface

- (user, 2026-12-24, "yes"; refinements from the user's advisor agent,
  adopted): `(spawn command &key attributes match app-id (lifetime 10))`;
  returns the process as today; claim key minted internally (the token, or
  a nanoid without the extension); a spawn with keywords runs entirely on
  the WM thread via `call-in-wm` (no fallback without a WM): validate every
  input, mint and `add_token`, flush, launch, install the claim closing over
  the pid. No keywords: today's path. ADR-006 rollback leaves an untagged,
  normally adopted window: accepted, documented in the docstring.
- Ordering (verified): river configures a new window only in
  `Window.manageFinish` (`river/Window.zig:797-873`), run on the WM's
  `manage_finish` (`WindowManager.zig:196-203`) or when the WM goes
  (`:177`). orrery's `add_token` precedes that `manage_finish` on the same
  connection, so river holds the token before the client can map; Emacs and
  GTK activate after map. Residual risk: a client that activates after its
  initial commit but before its first configure.
- Finding for the hold: a `.ready` window with no WM-requested dimensions or
  fullscreen gets no configure (`Window.zig:808-810`), so a held window must
  be proposed a size (the one it would get at its destination), or it never
  maps and never activates.

### inq-4 — attribute designator

- (user, 2026-12-24, "yes"; advisor agent argued refuse-over-cycle, adopted):
  grammar KEY OP VALUE in the last tab field (DEC-178): longest run of key
  characters, an operator from a table (only `=` now; room for `^=` `$=`
  `*=` `~=`), then the value; unknown operators refused, so later operators
  never change an existing designator's meaning. Parsed to
  `(:attribute key op value)`; one pure `attribute-matches-p` (EQUAL, or
  membership for an array). Domain: `attachable-p` windows, orphans
  included. One match: it; several: refused with the count; none: refused,
  no fallback to the focused window. Lisp: `(windows-with-attribute key
  value &key (test #'string=))` on the WM thread, WM order; cycling is
  explicit in config with `cycle-after`; docstring says to pass window
  objects to defcommands called from Lisp.

### inq-5 — pid

- (user, 2026-12-24, "yes"; advisor refinements adopted): window slot
  `pid`, integer or NIL (river's signed pid <= 0 → NIL), transient, not in
  restart state; river re-sends it per new WM. Pure `descends-from-p pid
  ancestor parent-of`: true when pid is ancestor or a descendant; rejects
  unknown/nonpositive pid or ancestor; bounded walk with cycle detection.
  Edge `proc-parent`: whole `/proc/PID/stat`, split after the last `)`,
  `parse-integer` the PPID; reuse `process-alive-p`'s parse
  (`t/session-script.lisp`); any error is a miss. Misses: reparenting after
  the launcher exits; Xwayland without `_NET_WM_PID`. pid reuse may
  mis-tag: best effort, documented. ADR-006: `pid` is river truth, outside
  rollback.
- Held-window size (user, "yes"): propose 0x0 (the client chooses,
  `river-window-management-v1.xml:457-459`; still a WM-requested size,
  `river/Window.zig:647-656`, so river configures); placement sends the real
  size. DEC-455 amended.

### inq-6 — verification

- (user, 2026-12-24, "yes"; advisor strengthening adopted). Unit: descent
  fixtures (self, chain, cycle, <=0, cap); stat parse (spaces, parens,
  newline); designator parse/match/resolve (one, several, none, orphans);
  claims with NIL box (claim context; focus only if current), pads
  unchanged; attributes before placement shown by a recording placement
  collaborator; hold decision (token, deadline, none pending, attached
  meanwhile), 0x0 proposal; isolation: two pending claims, wrong/foreign
  token, held window closes, stale destination, claim expires before hold,
  late/duplicate activation after release, app-id hint narrows without
  weakening; spawn: validation before launch, no-keyword unchanged,
  complete claimed spawn without the extension, cross-thread caller,
  synchronous launch failure, ADR-006 rollback through a real failing
  command (launch recorded, claim gone); `mint-activation-token` NIL when
  unbound. River (orrery harness): (1) token path with adoption test forced
  to fail, activation gated on an explicit post-map signal, held+hidden
  observed before it, context switched meanwhile, then exactly one tag and
  placement in the spawn context, no focus theft; (2) same scenario: an
  unrelated window with no activation placed untagged on time, observed by
  a passive signal, not polling that drives manage sequences; pinned
  patched river, no protocol errors. Fork: `test/activation.py` (own and
  foreign tokens forwarded). Acceptance (VH): `Super+e d/f/g` in config
  after promote; `config/projects.lisp:329` migrated. POL-002 row for
  `*activation-wait*`.

### inq-7 — river fork extension

- (a) (user, 2026-12-24, "yeah"): orrery supplies its own token (a minted
  nanoid) through an `add_token(string)` request on the fork's extension;
  river passes it to `wlr_xdg_activation_v1_add_token`. No round trip;
  `spawn` stays synchronous.
- (b) (user, 2026-12-24, "yep"): protocol `river_activation_v1`, global
  `river_activation_manager_v1` v1 (destroy; `add_token(token)`; event
  `activation_requested(window: river_window_v1, token)`), blocklisted for
  sandboxed clients as axis-bindings is. Forwards every window activation,
  not only orrery's tokens. Sent at once from `handleRequestActivate` with a
  manage wake-up, not queued into the window's `manageStart`: the user
  accepts this compromise but requires the rationale (smaller rebase surface,
  no `Window.zig` change) documented in the design and commented in the
  river code. Names only the WM's own `river_window_v1`; drops otherwise.
- (c) (user, 2026-12-24, "yes"): seam = `window-activation-requested (wm
  window token)` in the WM layer, called by the one river.lisp method, and
  `mint-activation-token (wm)`, NIL when the global is unbound. Global bound
  `:if-absent nil` with a comment, like axis-bindings. Absent: no token, no
  hold; `:match` or pid descent at adoption only. Fork: branch `activation`
  stacked on `axis-bindings`, tag `activation-1`, re-pin `flake.nix`, test
  `test/activation.py` (stated; no objection).
- IMP-078 (urgent focus) is unblocked by this extension: a foreign token's
  activation is a window asking for attention. Kept out of SL-052's scope;
  a seat/serial flag is left for a later protocol version if IMP-078 needs it.

### inq-8 — registered-token lifetime (raised by the advisor)

- (user, 2026-12-24, "agree"): DEC-458. The fork's `add_token` handler
  arms its own timer (wlroots' `token_timeout_msec`, 30 s) and listens to
  the token's destroy signal; teardown runs once whatever the cause; a setup
  failure destroys the just-registered token. Fork tests: unused token
  expires; used token destroyed once. orrery mirrors the TTL as a
  cross-referenced constant; a token hold ends at min(claim deadline, TTL);
  pid / `:match` run to the claim deadline. No protocol change.
- Drafting constraint (same reply; DEC-453 amended): claim settlement and
  hold release/retry key on placement done, not `window-new-p` (held windows
  have new-p clear; `settle-adopted-claims`, `src/wm/claims.lisp:132-144`).
- Drafting details (advisor, 2026-12-24, after inq-8; no inquiry needed):
  the mirrored token deadline is absolute, computed at registration (before
  launch), independent of the claim deadline. Direct and pad claims keep
  DEC-287's order, with the callback after adoption completes, as well as
  needing placement: a `greet-window` failure after direct placement
  (`src/wm/wm.lisp:597-603`) leaves the window new and must not settle it.

## Drafting rulings

- RV-295 F-1 (user, 2026-12-24, "yes"): a refused attribute merge at release
  warns, places the window untagged and settles the claim (DEC-453 amended).
- Layering (user, same reply; advisor's proposal): `send-manage-request` and
  `send` move from `orrery.session` to `orrery.wm`; the hold timer calls it;
  the stranded-stop fixture's encapsulate follows (DEC-453 amended).

## Evidence gathered in design

- Activation timing: Emacs (local build) copies `XDG_ACTIVATION_TOKEN` from
  emacsclient's env to the frame (`lisp/server.el:1459-1471`), sends it on
  raise only when the frame is visible (`src/pgtkterm.c:415-430`); frame
  creation waits for map-event at most `pgtk-wait-for-event-timeout`, 0.1 s
  (`src/pgtkterm.c:856-866, 7579`). Token therefore arrives after adoption,
  after the first configure and draw. Unmeasured; a headless-river
  `WAYLAND_DEBUG` measurement was offered and deferred by the user.
- River drops activation for windows (`river/Server.zig:527`, TODO for an
  rwm extension). New windows start shown; WM may hide
  (`river-window-management-v1.xml:484-509`). Orphans are "alive and hidden
  until an attach" (`src/wm/context.lisp:189`).
- Fork precedent: axis-bindings patch is additive (new XML, two modules,
  test; `build.zig` +3, `Server.zig` +5). Two upstream commits since the
  fork point.
- wlroots (`~/.local/src/wlroots`): token timeout 30 s
  (`types/wlr_xdg_activation_v1.c:369`), armed only for wlroots-minted
  tokens: pinned 0.20.2 `add_token` (`:422-435`) arms none; serial checked only when a seat is
  set (`:112`); `wlr_xdg_activation_v1_add_token` and
  `wlr_xdg_activation_token_v1_get_name` are public
  (`include/wlr/types/wlr_xdg_activation_v1.h:81-86`); the token string
  field is `WLR_PRIVATE` (`:38`).

## Review passes (2026-12-24)

- RV-295: early-feedback pass by the advisor agent during drafting, 78 rounds,
  F-1..F-23 fixed and verified.
- RV-296: the reviewing stage's pass, a cold read by a fresh-context agent of
  design.md alone (cross-section coherence, standalone legibility, scope and
  decision agreement), F-1..F-9 fixed and verified; DEC-453 amended for F-7.
- No further pass needed. RV-295 attacked each section; RV-296 attacked the
  whole document as a cold implementor reads it, after RV-295's fixes. A
  third pass would re-read the same surfaces. What stays unproven is
  empirical, not textual: ASM-007 and foot's natural activation timing,
  which plan-time probes and the user's acceptance check settle (RV-295
  F-21..F-23 carry the plan-time notes).

## Plan-time results (2026-12-24)

- Suites on the activation-3 pin (flake a3db884e), main f5d328f5, fresh
  `nix develop`: `just integration` 216 tests, 1599 checks, 0 failed
  (14.8 s); `just gate` green, lint 0 warnings. PHASE-01/EN-1 met at plan
  time; re-run if main moves far before PHASE-01 starts.
- foot timing probe: EVD-004 (disputes ASM-007). foot 1.28 activates right
  after its initial bufferless commit, before its first configure.
- River test 1 client: in-process Lisp xdg-shell client (plan.md,
  Plan-time findings). Protocol systems present: stable/xdg-shell,
  staging/xdg-activation, staging/single-pixel-buffer, stable/river-activation-v1.
- SL-051's `define-owned-slots` is on main: SL-052 lands second and adds
  its classification rows per phase; the rollback test is PHASE-07/VT-3.

## Implementation run (seat preflight, 2026-12-24)

- Range: PHASE-01..PHASE-09. PHASE-10 waits for the user's promote and
  restart; do not touch `config/`, and do not run `just promote`.
- User ruling: workers are Anthropic subagents (`capsule-worker` with a
  `model` override), not pi or quotient.
- Host gate, both at every phase exit: `nix develop -c just gate` and
  `nix develop -c just integration`. Baseline on `f2082ea8`: gate exit 0,
  lint 0 warnings; integration 216 tests, 1599 checks, 0 failed, 14.7 s
  (budget 25 s). No known failures.
- VCS is jj, in the default workspace. Commit by path
  (`jj commit <paths> -m ...`), then move `main` fast-forward only. Never
  `git stash`, `git checkout`, or a pathless commit: other sessions share
  this working copy and may advance `main`.
- Not this run's business: ASM-007 (held until PHASE-10/VH-1); IMP-232's fork
  half (waits on the user's fork posture). No river fork change or re-pin.
- Spawns run in the background: end the turn and wait for the notification.

## Fork test on the pinned river (PHASE-08/EN-2, VA-1; 2026-12-24)

`test/activation.py` exported from tag `activation-3` (27cfd29) by `git
archive`, run as `test/headless.py`'s header says against the dev shell's river,
`/nix/store/94mz3gixrw0abz7jpzly8klajn7dz1p5-river-0.6.0-dev/bin/river`
(`0.6.0-dev +xwayland`; flake.nix pins rev 27cfd29). Exit 0, 65 s:

```text
ok   test_wm_token_reaches_wm
ok   test_activation_during_manage_sequence_causes_another
ok   test_token_added_twice_is_used_once
ok   test_empty_token_is_ignored
ok   test_undelivered_activation_causes_no_manage_sequence
ok   test_foreign_token_reaches_wm
ok   test_other_clients_are_ignored
ok   test_destroy_is_honoured_for_other_clients
ok   test_activation_reaches_new_wm_only
ok   test_unused_wm_token_expires
ok   test_used_wm_token_is_destroyed_once
ok   test_river_exits_cleanly_with_a_pending_token
12/12 passed
```

## Mutations of the river tests (PHASE-08/EX-3; 2026-12-24)

In a private copy with its own ASDF cache; unmutated, the four tests pass (38
checks). "Test 2" is the bounded hold; "control" its negative control.

| fault | test 2 | control |
|---|---|---|
| the wake's timer is made, never scheduled | no release within 10 s | no wake fired |
| the raw absolute deadline is the delay | no release within 10 s | no wake fired |
| the absolute deadline, in seconds, is the delay | delay above the wait | no wake fired |
| the wake's manage request is dropped | no release within 10 s | no wake fired |

Also caught (the worker's run): the activation not recorded (test 1);
`proc-parent` always NIL, and the claim's pid 1 or NIL (test 2, foot half).

## Autonomy log
<!-- one line per envelope decision: phase, what, why, tier (decided / deferred / escalated) -->
- PHASE-02: ATTACHABLE-WINDOWS (src/wm/wm.lisp) extracted, shared by WINDOW-BY-ID, the `windows` query and WINDOWS-WITH-ATTRIBUTE; touches src/commands/queries.lisp, outside the design's impact table. Why: a third copy of the filter. (decided)
- PHASE-02: docs/control-socket.md gains a paragraph on `KEY=VALUE`, not in the design's impact table. Why: the user guide said a window argument is an `@id`. (decided)
- PHASE-02/VT-3: keyword `window-resolver` replaced by `window-argument`. Why: the tests reach the resolver through the shipped window type and never name it. (decided)
- PHASE-03/VT-1, VT-2: keywords naming internal functions (admit-claimed-window, checked-merge-attributes, settle-adopted-claims, stale-claim-p) replaced by names the tests use. Why: the tests drive adoption, not those functions (STD-002). (decided)
- PHASE-03: ADMIT-CLAIMED-WINDOW takes WM first; PLACE-ADOPTED (src/wm/wm.lisp) extracted, the normal placement shared by adoption, a claim with no box and PHASE-04's deadline release. Why: one placement, three callers. (decided)
- PHASE-04/EX-5: the wake's SEND-MANAGE-REQUEST runs in CALL-CONTAINED. Why: an error in the timer's own thread would end the process; the ticker does the same. (decided)
- PHASE-04/EX-5: ARM-TIMER, a thin function over MAKE-TIMER and SCHEDULE-TIMER, is the seam *ADOPTION-REQUESTS* records. Why: SBCL's functions are package-locked, and no unit test may start a real timer. VT-3's keywords follow: `:arm-timer`, and test names for `hold-window` and `greet-window`; VT-6's `settle-adopted-claims` likewise (STD-002). (decided)
- PHASE-04: ORPHANS filters ATTACHABLE-WINDOWS; WINDOW-ARGUMENT moved to t/fixtures/command-table.lisp (STD-003). (decided)
- PHASE-04: the applier tests were written with the code, not seen red first; four mutations, each failing a claims test, stand in: no entry test in settlement, hold before greet, minimise flag cleared on a hold, :drop keeping the bound claim. (decided)
- PHASE-05/EX-1: vendored generator patched (vendor/README.md, change 8): it failed on an element with no children, as river_activation_v1's `destroy` is, so EN-2's build claim was false. Why: DEC-001 vendors the library to patch it. (decided)
- PHASE-05: SECONDS-AFTER (src/model/handoff.lisp) is the one seconds-to-internal-time conversion, behind DEADLINE-AFTER, HOLD-DEADLINE, a claim's deadline and a token's expiry. Why: the shipped float wait made a float of the clock; a 0.5 s wait came out at 0.6 s after 30 days up. It signals on an infinite SECONDS. (decided)
- PHASE-05/VT-1, VT-2, PHASE-04/VT-6: keywords renamed to names the tests use (send-activation, a-token-release). (decided)
- PHASE-05: cold Opus review of the hold/release code, 126 mutants: 98 killed by the claims and pads tests, 8 by the wider suite, 20 survived. Four test gaps closed; the rest equivalent, or the timer below. (decided)
- PHASE-05, for audit: on the held path, a placement that signals after its tree edit loses the claim's callback (the next sequence decides :drop); the direct path runs it. Design sec-04 says a dropped window's claim did not place it, which is untrue there. No ordinary cause is known; the docstring states it. (deferred)
- PHASE-05, for PHASE-08: ARM-TIMER's body has no unit cover, as the fixtures replace it: a timer never scheduled, or given an absolute time, passes the unit suite. PHASE-08's river test of the wake must fail for both. (deferred)
- PHASE-06: the decoder's internal SAVED-WINDOWS renamed DECODE-WINDOWS, freeing the name the design gives the filter; the claims test helpers moved to t/fixtures/claims.lisp (STD-003). (decided)
- PHASE-06/EX-3: SNAPSHOT-EQUAL compares PENDING-HOLD-P as listed, but no test can isolate that: a changed flag also changes SAVED-WINDOWS, so SAME-SAVED-STATE-P already differs. (decided)
- PHASE-07: the launcher fixture (t/fixtures/launcher.lisp, SPAWN-SENT) records the launch with REQUESTS-SENT, itself built on CALL-WITH-DEFINITIONS; its stand-in process comes from `sb-impl::make-process`, so that the real `uiop:process-info-pid` reads it. An SBCL upgrade may break that one line. (decided)
- PHASE-07/VT-1, VT-2: keywords `recording` and `call-in-wm` replaced by `spawn-sent` and `with-running-wm`. Why: names the tests use (STD-002). (decided)
- PHASE-08: vendored proxy table synchronized, and a proxy forgotten before its pointer is freed (vendor/README.md, change 9; t/proxies.lisp, red first). Why: one integration run in several lost a WM proxy ("No wayland-proxy found for pointer") when the in-process client registered objects on another thread; the pointer and bar fixtures shared the hazard. DEC-001 vendors the library to patch it. Eight integration runs in a row green after. (decided)
- PHASE-08/EX-3: test 2 also checks the delay given to ARM-TIMER. Why: SBCL's clock starts with the image, so an absolute deadline in seconds is only a few seconds in a young test image, and the release alone would not show it. (decided)
- PHASE-08: FACT moved from t/events-headless.lisp to t/fixtures/subscribers.lisp (STD-003). (decided)
- PHASE-04/VT-2: keyword `*activation-wait*` replaced by `with-held-window`. Why: PHASE-06 moved the helper that names the variable to t/fixtures/claims.lisp. (decided)
- PHASE-09/EX-1: the full account of spawn's keywords is in docs/layout.md, under "Where new windows go"; README and docs/control-socket.md link to it. `bin/orrery` has no per-argument help to change. (decided)
- PHASE-09/EX-2: the whole `just perturb` green (`all: pass`), gate 31150 checks and 0 lint warnings, integration 220 tests, 1637 checks, 16.2 s of 25 s. (decided)

## PHASE-10 handoff (2026-12-24)

- Promoted, flake updated (orrery at `feebe75b`) and logged back in by the user.
- Live probe (EN-2): `focus-window 'sl052probe=no-such-window'` refused with
  "no window has"; `windows-with-attribute` fbound in the live image; the live
  river binary carries `river_activation_manager_v1`.
- Config migrated (EX-1): `go-to-zmx-session` tags and finds by attribute `zmx`;
  `Super+e d/f/g` tag and find by attribute `emacs` (role, then project id).
  Copied to the live config, uncommitted there and not loaded into the session.
  `check-config` clean, run in a bwrap sandbox.
- Finding: Emacs sends the token only when it raises a *visible* frame
  (`pgtk_raise_frame`), and `emacsclient --eval` does not raise. The bindings
  wait for the frame to show, then raise it. Without the wait the first tagged
  frame arrived untagged (2 of 2 traced runs); with it, all tagged (5 of 5).
- Sandbox evidence for ASM-007, with real `emacsclient -nc` on a headless river:
  tagged by token alone.
- Acceptance (VH-1, VH-2): asked to try `Super+e d/f/g` and zmx "go", each twice,
  the user replied "yeah it works. although it doesn't account for the transient
  nature of eg. buffers / minibuffer like ripgrep - but that can be a follow-up".
  Follow-up: IMP-235. The live `windows` query then showed two Emacs frames
  tagged (`dired orrery`, `ripgrep orrery`); no zmx-tagged window was open then.
- ASM-007 settled invalidated: Emacs does as it says (the live witness), but foot
  activates before its first configure (EVD-004), so the general claim is false.
  IMP-232 has the early case.
- INCIDENT: an earlier rehearsal ran on the host with DBUS_SESSION_BUS_ADDRESS
  unset. D-Bus autolaunched a second xdg-document-portal, which mounted the
  user's real shared documents inside the rehearsal's temp directory; the
  cleanup's `rm -rf` deleted the originals (about 13 files). The user has
  recovered most. Rehearsals since run in bwrap with an empty home.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-24 · PHASE-01..PHASE-10 complete, accepted by the user; next: audit

### Produced
- minted: IMP-228 — origin backlog item; SL-052 — this slice
- minted: DEC-451 — recognition; DEC-452 — river activation extension; DEC-453 — claim with optional placement and holds (amended: settle on placement; refused merge places untagged; send-manage-request moves to wm); DEC-455 — spawn interface (amended 0x0); DEC-456 — attribute designator; DEC-457 — window pid; DEC-458 — fork expires registered tokens
- minted: ASM-007 — clients activate only after map (validation plan: real-client VH, RV-295 F-21)
- minted: RV-295 — early design ledger (advisor raiser, designer responder); F-1..F-23 all disposed fix-now
- minted: RV-296 — design review pass (cold read by advisor), F-1..F-11 fixed and verified, concluded
- minted: ISS-076 — lost axis-binding stop
- amended: DEC-452 (activation-3), DEC-453 (context positional), DEC-458 (wlroots 0.20.3)
- design locked at run rev 86
- plan: plan.toml (PHASE-01..PHASE-10), plan.md, commitment-ledger.toml (303 rows, 1 variance)
- minted: EVD-004 — foot activates before configure (disputes ASM-007)
- minted: IMP-232 — early activations reach the WM (fork queueing + orrery bind-at-adoption)
- minted: RV-299 — plan review, sequencing (orrery.87, Codex), 13 verified, concluded
- minted: RV-300 — plan review, commitments (Sonnet), 11 verified, concluded
- design.md sec-01..sec-07 materialised; design-target selectors recorded
- IMP-078 — body notes it is unblocked by DEC-452; linked related SL-052
- research: `research/research.md` (gitignored) — governance, code map, river timing
- section drafts: `.doctrine/state/slice/052/sec-0N.md` (gitignored working copies; the run holds the bytes)

### Learned
- mem.fact.river.configure-needs-wm-dimensions — no WM size request, no configure; 0x0 counts
- mem.fact.doctrine.design-apply-needs-existing-node — create a node before another needs it
- user's Claude memories: second-implementation-cross-reference; postal-wake-the-peer; design-apply-acceptance-records-design-accepted (updated: any stage; use checkpoint_act)

### Open
- for audit: Autonomy log, the two PHASE-05 "deferred" lines (the timer one was answered by PHASE-08; the lost-callback one stands, design sec-04 wording)
- IMP-235 — tagged Emacs frames outlive their purpose (user, at acceptance)
- river fork: activation-3 (27cfd29) on axis-bindings-4, pinned by a3db884e (not made by this session); orrery's suite not yet run on it; handback in `handback.md`
- upstream river bugs (handback, 4) — user's call; river bans LLM-written reports
- ISS-076 — lost axis-binding stop leaves partial scroll progress
- DEC-287, DEC-178, REQ-020, DEC-100, IMP-084, DEC-336 — to amend at reconcile
- plan-time items settled (plan.md, Plan-time findings): in-process Lisp client for river test 1; foot probe (EVD-004); SL-051 landed first, so rows per phase and the rollback test in PHASE-07; suites green on activation-3
- fork comment on activationRequested to follow the design's wording at the next re-pin (outside this plan)
- IMP-232 fork half waits on the user's fork posture
