# Notes SL-011: Control socket and orrery CLI: commands and picker queries over JSON lines

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-06 · reconciled (REV-012 done); closing

### Produced
- All nine phases done, plan order 01 02 03 04 05 09 06 07 08, six charters (`orchestration.md` § Run progress). Code commits, after the 2026-12-06 metaedit rewrite (§ Implementation run, commit ids): fb9780fa (flake) · ac6c9c18 (01) · 489c9dbb (02) · 66cc4746 (03) · 30449426 (04) · 03e6b444 (05) · dd1b39cf (09) · d466b126 (06) · 81d8e4b7 (07) · b4c8677c (08).
- Final host gate (C6, PHASE-07 tree; PHASE-08 changed README only): test 4388 / 0 · lint 0 warnings (builds orrery-cli, shellcheck) · integration 779 / 0 · style-independence pass, perturbation 14 rows.
- Every routed negative control shown red; counts per phase in § Autonomy log and § PHASE-NN run.
- PHASE-08 VH-1 passed (§ PHASE-08 run). Outside the repo, the user's: river init exports ORRERY_SOCKET; orrery-cli via home-manager; init.lisp binds Super+j / Super+Shift+j to the pickers.
- Minted: ISS-014 — window picker shows only ids (noctalia dmenu and the tab); ISS-015 — session-script tests leave sockets in the real runtime dir.
- Audit inputs: § Autonomy log (deferred and variance lines, incl. the seat's STD-001 ruling); variance rows in `commitment-ledger.toml` (`phase = "PHASE-NN"`); `.doctrine/state/slice/011/phase-0{1,3,4,6}-api.md`, `phase-07-client-spec.md` (gitignored runtime contracts).

### Learned
- mem.pattern.orrery.negative-control-scratch-copy — set CL_SOURCE_REGISTRY inside `direnv exec`, or controls run against the repo.
- mem.fact.orrery.sbcl-accept-wakes-on-shutdown — `socket-shutdown :io` wakes `socket-accept`; close does not.
- mem.fact.orrery.layer-shell-startup-race — from the IMP-062 live check (design stage).

### Open
- RV-050 — waived, unconcluded, no findings (user ruling: leave it).
- ISS-014 — window picker shows only ids under noctalia dmenu; backlog.
- IMP-065 — focus-window by id, deferred.
- IMP-081 — relative value syntax, split from IMP-056 at reconcile.
- IMP-082 — `scripts/session` removes a stale socket (DEC-121 offer, answered yes after close).
- IMP-083 — command discoverability (`orrery help`), raised after close.

### Reconciled
- Audit fix landed as f898cbbc (was ad9e0e0d); ISS-015 fixed by it.
- RV-059 § Reconciliation Outcome; REV-012 (STD-001, REQ-020 active, REQ-027, REQ-028, SPEC-001 § Control interface, PRD-001, PRD-002); DEC-090/103/121 notes; IMP-056, IMP-060 done.
- Residual: conformance reads `t/session-script.lisp` undelivered (audit fix has no delta slot); observation 01a24b18.

### Close gate (2026-12-06)
- Committed trunk 7ac93e0a, clean jj workspace: test 4467/0 · lint 0 · integration 821/0 · perturb 13/14. The red row (keymap-root) is SL-012's test reading the shipped root keymap: ISS-016. SL-011's own tree was 14/14 at audit (RV-059 § Audit gate). User closed on that basis ("Close SL-011").
- `doctrine check gate` in the main working copy is red from SL-012's uncommitted seat work (`click-focus` undefined), not SL-011.

### Rejected for memory
- Audit-fix delta gap and the append-newline quirk are doctrine tool friction: filed as observations 01a24b18, 01a24b19, not memories.

## Further review (2026-12-06, after RV-047 concluded)

No further design pass is needed. RV-047 ran five rounds, and every finding was
verified against disposable probes of the exact primitives (sockets, socat and
timeout, SBCL compile, call-in-wm). What is left can only be settled in code:
ASM-003 (accept wakes on shutdown or connect-to-self), which sb-posix or alien
calls give stream deadlines and directory owner and mode, and POL-001 on the
first converted command. The first server phase tests each of these. If a pass
were run anyway, it would probe the stop sequence's interaction with the accept
thread's own listener use, and the argument resolver's refusals against live
context changes.

## Plan (2026-12-06)

Nine phases (array order 01 02 03 04 05 09 06 07 08); commitment ledger 303 rows. Plan reviews RV-048 (commitments, 11 findings) and RV-049 (sequencing, 10) concluded, all verified (RV-049 F-10 tolerated). RV-048 F-1 changed the design: stop unlinks right after admission ends (user's choice; relocked, RV-050 waived).

## Implementation run

Seat: /super-orchestrator (Opus 5.5), started 2026-12-06. Order 01 02 03 04 05 09 06 07 08 in six charters (C1 01 · C2 02+03 · C3 04+05 · C4 09 · C5 06 · C6 07+08); halt before audit. Charter plan and standing facts: `orchestration.md`.

User rulings (2026-12-06): six charters as sketched; Opus reviews PHASE-06 only; RV-047's raiser verification is left to /audit. RV-047, RV-048, RV-049 concluded and RV-050 waived; do not reopen.

Preflight:
- PHASE-01/EN-2 done by the seat: flake.nix gains `com_dot_inuoe_dot_jzon` (sbcl.withPackages), `socat` and `jq` (dev tools); commit 9682f4cd. jzon loads on the host (`com.inuoe.jzon:stringify` → `[1,2]`).
- Host baseline after the flake change: `just test` 4041 pass / 0 fail; `just lint` 0 warnings; `just integration` 517 / 0; `just style-independence` pass.
- Host gate command: `direnv exec . just <recipe>` from the repo root (the session PATH predates the flake change; direnv exec picks up the new closure). `nix build .#orrery-cli` host-only (C6).
- pi jail (quotient write form, re-probed after a quotient reconnect picked up the new closure): `just test` 4041 / 0; `just lint` 0 warnings on the second run (first run fatal: ISS-008 cold cache; run lint twice before diagnosing). Has sbcl (jzon loads), socat, jq, just; no nix, no jj, no shellcheck (shellcheck runs inside `nix build`, host-only). The jail shares `~/.cache/common-lisp` with the host: don't run a host gate and a jail compile at the same time. `just integration` / `just style-independence` host-only. Socket tests are run by the sub-orchestrator on the host.
- Env: CLAUDE_CODE_DISABLE_BACKGROUND_TASKS unset (spawns run in the background; parent woken by notification); CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH unset (default; Sonnet/Opus spawns available); permission mode auto.
- Other writers at preflight (`jj st`): uncommitted `.doctrine/` files (backlog 064, memories, observations, review 031/045/046/051) and `AGENTS.md`. Never touch or commit them. `src/commands.lisp` and `src/context.lisp` were clean at preflight; re-check at PHASE-04/EN-2.

- **Commit ids (2026-12-06, after VH-1).** The user's `jj git push` refused commits with no author/committer (jail commits; fixed in flakes c79a2345). `jj metaedit` on 12 such commits rebased every unpushed descendant, so ids cited above and in `orchestration.md` and record-delta are pre-rewrite. Map, code commits, old → new: 9682f4cd → fb9780fa · 98c88348 → ac6c9c18 · ff68d3aa → 489c9dbb · 30b978a4 → 66cc4746 · 98f5befe → 30449426 · 2458b36e → 03e6b444 · 2b8defed → dd1b39cf · 0b8e01f0 → d466b126 · 47904fb5 → 81d8e4b7 · 65f26f8d → b4c8677c. Change ids are stable; `jj evolog -r <change>` resolves any other.

## Autonomy log

(phase · what · why · tier: decided / deferred / escalated)
- PHASE-01 · ledger staleness check: not stale (12/12 sections and fingerprints; 293/303 quotes verbatim, the 10 others retired or RV-047 review rows, none governing PHASE-01) · Sonnet drafted the sheet · decided
- PHASE-01 · fixed the names the design leaves open (entry/parameter/type/request/call/request-error structs, find-type, wire-name, error-reply, encode-reply, encode-item, item-line, snake-case) in the runtime API contract `.doctrine/state/slice/011/phase-01-api.md` · tests and code need one vocabulary; design names only the main functions · decided
- PHASE-01 · parser edge cases: "@" alone, "", "0"/"00" and integers < 1 are bad-arguments for context; positions are 1-based · EX-3 leaves them open; DEC-112 positions start at 1 · decided
- PHASE-01 · perform-call resolves every argument even after a refusal, reports only refusal texts in (:refused …), signal order · EX-5 open on these · decided
- PHASE-01 · :objects items encode plist values directly (T true, NIL false); :integer NIL → null; duplicate JSON keys: last wins (jzon default), not malformed · EX-6/EX-4 silent; `commands`' optional must be false · decided
- PHASE-01 · EX-9's "t/layers.lisp agrees with orrery.model exports": t/layers.lisp lists only the facade, unchanged until PHASE-03; the layer check is what applies · plan wording drift, no impact · decided
- PHASE-01 · fixed two test defects pi worked around (test helper built calls from a different table; a resolution test passed a string as a window), removed the workarounds (entry looked up by wire name; resolve only id designators) and added perform-call-resolves-every-argument-through-its-type · tests are mine to correct; the workarounds contradicted EX-5 · decided
- PHASE-01 · pi review: bad-arguments text reads "window: expected window, got …" not the design's example "expected @id"; kept · design gives it as "e.g." and § Error names says a message promises nothing · decided
- PHASE-01 · pi review nits accepted: NIL :id encodes null; a parameter whose type is missing from the table reports bad-arguments (PHASE-03 checks types at compile time); muffle-warning assumes warn's restart (refuse uses warn) · decided
- PHASE-02 · ledger staleness check: not stale (12 sections; same 10 non-verbatim retired/RV rows); C-247 sits under the design's pure heading but the plan places the test in the integration suite (call-in-wm needs a WM): plan resolves · decided
- PHASE-02 · call-unwound exported from orrery.session only, beside no-answer; the facade does not re-export no-answer either · EX-1 says "beside not-running and no-answer" · decided
- PHASE-02 · F-2 test helper `call-in-wm-outcome` kept local to t/shutdown.lisp (single user), joins with a 5 s bound so the red run fails instead of hanging the suite · decided
- PHASE-03 · contract `.doctrine/state/slice/011/phase-03-api.md` (Sonnet): expansion reads *command-table* once, check is a name+kind probe, publish builds from that read with #'NAME; lock seam *definition-stage-hook* (:blocked on a failed try-grab, :publish before the setf) as the overlap test's hold point · EX-3 needs a deterministic hold point; ledger variance on C-61 · decided
- PHASE-03 · compile-time registry is the type name only (*compile-time-types*), never cleared; the table is written only at load · parse/resolve forms may name later helpers; keeps one setf; variance on C-42 · decided
- PHASE-03 · commands' `doc` field is the docstring's first line in JSON and line · the line is built from field values; variance on C-131 · decided
- PHASE-03 · tests read the shipped `commands` entry and `string` type only to put them in a table the test builds (shipped-commands-entry, shipped-string-type); no test asserts on the shipped table · STD-001 concerns user values; narrow exception · decided
- PHASE-03 · review refactors by the orchestrator: before-tab generalised to model `text-before` (replaces a duplicate first-line), `table-entry-list` moved to orrery.model (owns the table's representation), define-parameter-type binds its form once, "an optional" grammar, author-contract docstring rewritten to describe the body's contract · DRY and EX-5 · decided
- PHASE-03 · review findings accepted without change: overlapping-definitions leaves threads alive only after a timeout, i.e. on an already failing run · decided
- PHASE-03 · strengthened two Sonnet tests found weak by negative controls: malformed-definition gains `(&rest (more string))` (the `&rest` candidate stayed green: `(&rest more)` still errored on the bare symbol); the cold-compile test counted only compile-file's warnings-p, which ignores style warnings, so the no-declaim candidate stayed green — it now counts every warning in the child · a control that cannot fail is no control · decided

- PHASE-04 · ledger staleness check: not stale (12/12 fingerprints; same 10 non-verbatim retired/RV rows); 36 governing rows quoted in the sheet · Sonnet drafted the sheet · decided
- PHASE-04 · shell commands (15) convert: "everything a key can bind" covers them; 68 commands in all (29 hand-written + 15 shell + 24 side), not ~55/~60 · variance on C-11 · decided
- PHASE-04 · the existing define-shell-commands test registers test-shell-command in the live table at load; left unchanged · EX-1 forbids changing existing command tests; no test reads the shipped table · decided
- PHASE-04 · one `id-resolver (lookup noun)` builds both types' :resolve; exported from orrery.commands as a test hook, facade unchanged · DRY · decided
- PHASE-04 · `exit-session-unsupported-text` in wm.lisp holds the one refusal text (`version` is not visible in orrery.commands); send-exit-session's guard warns with it · design shows the text inline; variance candidate · decided
- PHASE-04 · window-by-id placed after announce-window: the design's anchor `window-of` is in src/river/river.lisp · known plan variance · decided
- PHASE-04 · check-attachable now refuses for detach and move too (one site serves all three) · EX-3's attach site is that function · decided
- PHASE-04 · lookup/resolver tests use a string-yielding test minter and look up by copy-seq'd ids, so an eq lookup fails (control A red) · production ids are nanoid strings · decided
- PHASE-04 · F-7/F-8 tests run real command functions through perform-call over a test-built table with an untyped (identity) parameter; the shipped context/window types are not unit-tested (would read the shipped table, STD-001) · their wiring rests on VT-1/VA-1 and PHASE-09 · decided
- PHASE-04 · pi review nits: stale "warn" wording in four docstrings/comments fixed by the orchestrator; cycle-rule stays defun though Super+w binds it (EX-1's explicit list wins; it is not on the socket) · decided

- PHASE-05 · sheet drafted by the orchestrator (small): position 1-based in context-sequence; windows' contexts in sequence order; title is the raw window-title (null when none), not window-label's fallback; `focused` via focused-window, which reads current-seat = the primary seat when no binding runs (socket calls bind no *seat*) · design § Queries names focused-window as the reader · decided
- PHASE-05 · tests drive the shipped contexts/windows entries: `shipped-commands-entry` generalised to `shipped-entry (wire-name)` (one helper), each test builds a table holding only the entry under test · plan EX-2 requires driving the shipped queries through perform-call; extends C2's narrow STD-001 exception by two entries, no assertion on the shipped table's composition; flag for audit · decided
- PHASE-05 · orrery.wm exports context-id, context-name, context-cell (pi's code reached them with `orrery.wm::`) · a query in orrery.commands reads them; no internal references across packages · decided
- PHASE-05 · friction: the pi jail has no jj on PATH, but pi found and ran /nix/store/…-jujutsu-0.46.0/bin/jj (version/status probe only; op log shows no pi write) · observation recorded · decided
- seat · STD-001: tests drive shipped `commands`, `contexts`, `windows` entries via `shipped-entry` in a test-built table (C2, C3). PHASE-05/EX-2 requires it; plan outranks the orchestration note. No test asserts on the shipped table. · deferred (audit variance)

- PHASE-09 · ledger staleness check: not stale (12/12 fingerprints; same 10 non-verbatim retired/RV rows); 23 governing rows quoted in the sheet · Sonnet drafted the sheet and tests · decided
- PHASE-09 · contract `.doctrine/state/slice/011/phase-09-api.md`: `answer (line provider)`, no timeout argument; the no-answer test holds the WM thread past call-in-wm's own 5 s default (≈5 s of suite time) rather than widening answer's shape or adding a special · plan EX-1 fixes answer's shape; holding is deterministic, not timing · decided
- PHASE-09 · `answer`/`current-command-table` exported from orrery.session only; facade unchanged (PHASE-06 adds its two) · EX-5 of PHASE-06 owns the facade · decided
- PHASE-09 · Sonnet registered t/control-headless.lisp in orrery.asd (appended, `:depends-on ("headless")`) so its red ran; pi added the src entry · the charter gave both asd entries to pi; order unchanged · decided
- PHASE-09 · fixed pi's answer: it passed parse-request's request-error into validate-request (type error on a malformed line) · orchestrator edit, smaller than a brief · decided
- PHASE-09 · pi review F1 accepted: outcome-reply ran inside the handler-case, so a fault building a reply was answered failed; now `:no-error`, so it escapes to PHASE-06's internal; test `a-fault-building-the-reply-is-not-failed` added (control E red) · design § Error names: failed is the command's error · decided
- PHASE-09 · pi review F2 (provider count asserted on the success path only) accepted without a test: answer reads the provider in the first binding of one let*, before any branch · code read is proportionate · decided

- PHASE-06 · spike first (host): ASM-003 holds via shutdown(2); close alone does not wake accept; connect-to-self unusable (path unlinked before the wake) · charter's interrupt condition not met · decided
- PHASE-06 · contract `.doctrine/state/slice/011/phase-06-api.md`: identity by lstat (fstat gives the sockfs inode); accepted socket non-blocking so the write deadline holds; sb-sys:with-deadline for whole-line read and whole-reply write, outside answer; bounds captured at start (the thread sees only globals); test seam *start-step-hook* (:bound :listening :serving) · design leaves the calls open (§ Assumptions) · decided
- PHASE-06 · stop step 5 shuts the served connection down (socket-shutdown, under the server lock) instead of closing it from the stopping thread · closing a descriptor another thread owns risks reuse; client-visible effect is the design's · decided (design clarification, audit variance)
- PHASE-06 · line limit counts octets (64 kB = 65536 octets); invalid UTF-8 answers malformed · Opus review: characters let ~256 kB through and invalid UTF-8 blocked to the deadline · decided
- PHASE-06 · partial line at end of input is a line, except while stopping (then no line) · Opus review S2: stop's step 5 would otherwise run a half-sent request after stop returned · decided
- PHASE-06 · stop idempotent (recorded identity cleared after step 2; a second stop returns T, touches nothing); main stops the server in an unwind-protect cleanup · Opus review nit and S3 · decided
- PHASE-06 · relative socket paths refused (not absolute); accept failure while serving sleeps 0.1 s · Opus review nits · decided
- PHASE-06 · rollback after the thread started: stop replaces the listener's release (it ran unlink-if-ours after stop closed the listener — VA-4 violation found on the orchestrator's code read) · decided
- PHASE-06 · stop's 2 s join is fixed by design while the deadlines are configurable: with read+write deadline ≥ 2 s a silent client makes stop report "in flight" though nothing is · design bound kept; flag for audit (record in design or derive the join) · deferred
- PHASE-06 · bind-to-lstat window: a replacement between bind and lstat would have its inode recorded; same class as the accepted check-to-unlink residual, not named in the design · deferred (audit: document the residual)
- PHASE-06 · tests strengthened by the orchestrator: unsettled-stop test checks the file is gone during the join (unlink-after-join candidate otherwise green); idle-stop test serves once and waits before stop (no-shutdown candidate otherwise green: stop raced the loop's top); bounds test sets the globals (a let cannot reach the thread) · a control that cannot fail is no control · decided

- PHASE-07 · contract `.doctrine/state/slice/011/phase-07-client-spec.md` (orchestrator): stderr on err is `ERR: MESSAGE` with the reply's err name (design's `NAME: message` read as the error's name, DEC-119 "name and message"); usage error exits 2; ORRERY_CLI is the packaged program's path · design leaves these open · decided (design clarification, audit variance candidate)
- PHASE-07 · ledger staleness check: not stale (12/12 fingerprints; same 10 non-verbatim retired/RV rows); 41 PHASE-07 rows quoted · Sonnet drafted the sheet and tests · decided
- PHASE-07 · bin/orrery validates ORRERY_TIMEOUT and the path in one `jq -n` (grep/sed/awk are not runtime inputs); path length not checked by the client (connect fails, exit 2) · EX-2 names the character grammar only · decided
- PHASE-07 · `git add bin/orrery`: the flake reads git-tracked files only (flake.nix header); nix build failed until then · decided
- PHASE-07 · ORRERY_CLI set by the `with-cli` justfile variable in `integration` and `style-independence` (the latter loads the integration suite too); a bare `sbcl --script scripts/perturb-defaults.lisp` now needs ORRERY_CLI set by hand or the F-6 test fails · EX-3: unset fails, never skips · decided
- PHASE-07 · pi wrote bin/orrery in parallel with the Sonnet test run, so Sonnet's red run was partly confounded; replaced by the orchestrator's control E (client absent: 17/18 client tests red, the F-6 test green as it runs the package) · orchestration error, recovered · decided
- PHASE-07 · pi's err line carried a literal `ERR: ` prefix (it read the spec's placeholder literally); fixed by the orchestrator · decided
- PHASE-08 · sheet drafted by the orchestrator; README section by pi; flipped `completed` with EN-1 (promotion) and EX-2/VH-1 pending · SL-010 PHASE-07 precedent; river init and the profile are outside the repo, the human's · decided
- PHASE-08 · README example replaced with orrery's own move-window and contexts (pi's used `orrery:context-sequence` etc., not exported from the facade, and an invented move-window signature); exit-1 row names the error, not NAME · orchestrator review · decided

## PHASE-01 run (C1)

- Code commit 98c88348 (orrery.asd, src/packages.lisp, src/model/control.lisp, t/control.lisp). record-delta `--commit 98c88348 --force` (range swept 5 foreign doctrine commits). verify-vt PHASE-01: VT-1..3 PASS.
- VA-2 host gate: `just test` 4168 / 0 (baseline 4041 + 127 control checks in 44 tests); `just lint` 0 warnings (twice); `just integration` 517 / 0; `just style-independence` pass. Cold-cache load of `orrery` (fresh XDG_CACHE_HOME): no orrery warning.
- VA-1: layer check passes in lint; table functions build new alists (acons + remove), test `adding-an-entry-gives-a-new-table-and-leaves-the-old-one` asserts the old table unchanged.
- Negative controls (scratch copy, CL_SOURCE_REGISTRY pointed at it, control suite only; baseline 127 checks 0 failed): A table-add-entry mutates its argument → 2 failed; B function applied despite a resolution refusal → 1; C empty :ids/:strings → null → 2; D designators not split at tab → 2; E parse-request accepts trailing content → 2; F omitted optionals passed as NIL → 2; G resolve only id designators → 1; H command/query clash of one symbol ignored → 1.
- Friction: `asdf:load-asd` on a scratch copy still loaded the repo's system (CL_SOURCE_REGISTRY wins); the first negative-control batch ran green against the real code. Point CL_SOURCE_REGISTRY at the copy.

### Review passes
- Sonnet (capsule-worker): phase sheet + ledger staleness (not stale) · tests t/control.lisp (43, red 43/43 for undefined functions) — two test defects found at implementation.
- pi implement (deepseek-flash): control.lisp, 22 requests, $0.060; worked around two test defects instead of stopping (logged above). Continuation: workarounds removed + refactor, 13 requests, $0.021.
- pi judgement: perform-call order and table-add-entry signalling clean; one contract/design wording conflict (kept) and three nits, 5 requests, $0.020.

## PHASE-02 run (C2)

- Code commit ff68d3aa (src/packages.lisp, src/session/session.lisp, t/shutdown.lisp). record-delta `--commit ff68d3aa --force`. verify-vt PHASE-02: VT-1, VT-2 PASS.
- VA-1 red (incorrect candidate = the unchanged call-in-wm body, with only the call-unwound condition added so the test compiles): `just integration` 522 checks, 2 failed, both in `call-leaving-by-restart-fails-promptly` (caller :HUNG; elapsed ≈5 s, the join bound); the later-call check passed (the WM survives; only the caller strands). Green after the fix.
- VA-2 host gate: `just test` 4170 / 0; `just lint` 0 warnings; `just integration` 522 / 0; `just style-independence` pass.
- Double settle: the cleanup fills only an empty outcome and is the single signal site; `call-returns-its-values-and-signals-its-errors` covers values and errors after the change.

### Review passes
- Sonnet (capsule-worker): F-2 control tests + call-unwound condition/export; red shown on host. Reason: contract test transcribed from EX-2 (user-approved tiering).
- pi implement (deepseek-flash): unwind-protect cleanup in call-in-wm, 13 requests, $0.009, clean first time.
- Orchestrator read the diff: matches EX-1.

## PHASE-03 run (C2)

- Code commit 30b978a4 (orrery.asd, src/model/control.lisp, src/packages.lisp, src/session/command-table.lisp, t/cold-cache.lisp, t/control.lisp, t/fixtures/command-table.lisp, t/layers.lisp). record-delta `--commit 30b978a4 --force`. verify-vt PHASE-03: VT-1..4 PASS.
- Red before code: 16 new tests failed on the stub (unbound *command-table*).
- VA-2 host gate: `just test` 4241 / 0; `just lint` 0 warnings; `just integration` 524 / 0 (cold compile included); `just style-independence` pass. defcommand's docstring states the author contract (check, then change; refuse only before the first change).
- VA-1 and negative controls (scratch copy per candidate, rsync + touch, the copy's justfile/CL_SOURCE_REGISTRY; red proves the copy loaded): lock removed → 4 failed (two-overlapping-definitions-both-land, of-two-clashing-overlapping-definitions-exactly-one-lands, a-definition-waits-while-the-definition-lock-is-held); defun before the check → 3 (a-rejected-definition-leaves-the-previous-function-and-entry, clashing overlap); entry holds the symbol → 3; commands reads *command-table* → 5; defquery drops :line → 3; `&rest` accepted → 1 (after strengthening; first run 0); declaim removed → cold test 1 failed (after the warning-count fix; first runs 0); define-parameter-type without its compile-time eval-when → cold test 1 failed.
- Friction: cold-test controls first ran with CL_SOURCE_REGISTRY set outside `direnv exec`, which the .envrc overrode to the repo: they loaded the repo, not the copy. Set it inside (`direnv exec . env CL_SOURCE_REGISTRY=… sbcl`).

### Review passes
- Sonnet (capsule-worker, continued): sheet + contract + ledger quotes (35 rows), then scaffolding (exports, asd, stub) and tests. Reason: sheet with verbatim quotes and contract tests transcribed from EX-1..6. Two tests were weak (see Autonomy log).
- pi implement (deepseek-flash): command-table.lisp, 19 requests, $0.044, green first time.
- pi judgement: expansion order, eval-when coverage, check-before-defun, lock release, overlap determinism all confirmed; 2 should + 5 nits, 15 requests, $0.042. Adjudicated above.


## PHASE-04 run (C3)

- Code commit 98f5befe (src/commands/commands.lisp, src/packages.lisp, src/wm/context.lisp, src/wm/wm.lisp, t/commands.lisp, t/context.lisp, t/control.lisp, t/fixtures/command-table.lisp, t/fixtures/ids.lisp, t/fixtures/wm.lisp). record-delta `--commit 98f5befe --force`. verify-vt PHASE-04: VT-1..4 PASS. EN-2: commands.lisp and context.lisp clean at start.
- Red before code: 13 new tests failed (undefined lookups/resolver; F-7 and F-8 gave `(:done …)` not `:refused`); the equal-version F-8 test was green by design (guards over-refusal).
- VA-2 host gate: `just test` 4308 / 0; `just lint` 0 warnings; `just integration` 524 / 0; `just style-independence` pass.
- VA-1 greps: no keymap, bindings.lisp or scripts/layers.lisp change; `warn` in context.lisp only at the two orphaning notes (detach-from-context, remove-context); stays-defun set = helpers + focus, move, split, group, set-rule, cycle-rule, move-edge, set-style, enter-keymap (29 hand-written defcommands, 22 helpers/stays + id-resolver as defun). The existing exit-session version-3 test is unchanged and green.
- Negative controls (scratch copy per candidate, rsync + touch, CL_SOURCE_REGISTRY inside direnv exec, own cache; baseline 4308 / 0): A context-by-id with eq → 3 failed; B window-by-id without attachable-p → 2; C resolver returns NIL without refusing → 2; D exit-session requests the exit unconditionally → 1; E remove-context's last-context refusal back to warn → 1; F resolver passes (:id …) through → 6; G name-context's taken-name refusal back to warn → 1.

### Review passes
- Sonnet (capsule-worker, continued): sheet + contract `.doctrine/state/slice/011/phase-04-api.md` + inventory + ledger quotes, then tests and fixtures. Reason: verbatim quotes, defun inventory, contract tests from EX-2/4/5/7. Tests strong at first try (all seven controls red).
- pi implement lane 1 (types, lookups, refuse sites, exit-session): 34 requests, $0.063, green first time.
- pi implement lane 2 (22 nullary + 2 macros): green first time; cost ≈ $0.03.
- pi judgement over the conversion diff: hit its 20-request ceiling before answering; a 1-request continuation answered: no blockers/shoulds, 4 nits (adjudicated in the Autonomy log). ≈ $0.04.

## PHASE-05 run (C3)

- Code commit 2458b36e (orrery.asd, src/commands/queries.lisp, src/packages.lisp, t/control.lisp, t/fixtures/command-table.lisp). record-delta `--commit 2458b36e --force` (status flip warned of 2 foreign doctrine commits in the default range). verify-vt PHASE-05: VT-1, VT-2 PASS.
- Red before code: 12 new tests failed (shipped entry NIL: queries undefined).
- VA-1 host gate: `just test` 4335 / 0; `just lint` 0 warnings (twice); `just integration` 524 / 0; `just style-independence` pass.
- Negative controls (scratch copy per candidate, as PHASE-04; baseline 4335 / 0): H contexts in recency order (wm-contexts) → 6 failed; I windows unfiltered → 2; J title through window-label → 2; K focused read from the first context's cell → 1; L 0-based positions → 2; M a window's contexts in recency order → 6.
- Orchestrator refactor after pi: exports instead of `orrery.wm::`; kept the order-preserving filter for a window's contexts (`intersection` does not promise order).

### Review passes
- Sonnet (capsule-worker): 12 query tests + `shipped-entry`. Reason: contract tests transcribed from EX-1/EX-2, byte-exact lines. All six controls red at first try.
- pi implement (deepseek-flash): queries.lisp + asd; green, but hit the 35-request ceiling before answering (tree checked: work complete). ≈ $0.05.
- Orchestrator read the diff (no pi review: phase is small, per charter).

## PHASE-09 run (C4)

- Code commit 2b8defed (orrery.asd, src/packages.lisp, src/session/control.lisp, t/control-headless.lisp). record-delta `--commit 2b8defed --force`. verify-vt PHASE-09: VT-1..3 PASS.
- Red before code: suite control-headless 12 checks, 9 failed (answer, current-command-table undefined); the 3 passing were the hold-acquired checks and a vacuous mailbox check.
- EX-4 host gate: `just test` 4335 / 0; `just lint` 0 warnings; `just integration` 560 / 0 (524 + 36); `just style-independence` pass.
- VA-1 and negative controls (scratch copy per candidate, CL_SOURCE_REGISTRY pointed at the copy, path printed to confirm; control-headless suite only; baseline 36 / 0): A current-command-table returns the table captured on its first call (constant table, VA-1) → 7 failed; B perform-call given a second provider read → 1; C validation run on the WM thread → 3; D call-unwound not mapped → 1; E outcome-reply inside the handlers → 1.

### Review passes
- Sonnet (capsule-worker): sheet + ledger staleness + 9 tests. Reason: contract tests transcribed from EX-1..3 and the F-4 control. Tests sound on reading; no strengthening needed.
- pi implement (deepseek-flash): control.lisp, asd, exports; 21 requests, $0.021. Missed: request-error passed into validate-request (fixed by the orchestrator).
- pi judgement: both properties PASS; F1 (reply built inside the handlers) accepted and fixed; F2 accepted without change. 10 requests, $0.030.

## PHASE-06 run (C5)

- Code commit 0b8e01f0 (orrery.asd, scripts/perturb-defaults.lisp, src/packages.lisp, src/session/control.lisp, src/session/main.lisp, t/control-headless.lisp, t/control.lisp, t/fixtures/command-table.lisp, t/fixtures/control-socket.lisp, t/layers.lisp). record-delta `--commit 0b8e01f0 --force`. verify-vt PHASE-06: VT-1..3 PASS.
- VA-1: ASM-003 validated (`doctrine knowledge settle`). Spike (SBCL 2.6.9): a thread in `socket-accept` returns at once with EINVAL (`invalid-argument-error`) after `socket-shutdown :io` on the listener; `close` of the descriptor does not wake it (join timed out). Calls chosen: deadlines `sb-sys:with-deadline` (signals `deadline-timeout`, a serious-condition) with the accepted socket in non-blocking mode (blocking writes ignore the deadline); identity `sb-posix:lstat` dev/ino (not `fstat`: sockfs inode); directory owner/mode `sb-posix:stat` `stat-uid`/`stat-mode` vs `sb-posix:getuid`. Tests: stopping-an-idle-server-…, stopping-with-a-silent-client-connected-….
- Red before code: 11 pure + 26 headless tests failed (undefined functions); review follow-up tests red on the pre-fix code (invalid UTF-8 answered internal; octet limit read as characters; relative path accepted).
- VA-3 host gate: `just test` 4388 / 0; `just lint` 0 warnings; `just integration` 687 / 0; `just style-independence` pass; full perturbation run (all 14 rows incl. read-deadline, write-deadline, line-limit) pass.
- VA-2 and negative controls (scratch copy per candidate, rsync + touch, CL_SOURCE_REGISTRY inside direnv exec, loaded path printed; control-headless suite; baseline 163 / 0), final code: A no rollback after bind → 7 failed; B reply write without a deadline → 2; C stop claims settled with a call pending/started → 6; E unlink without the ownership check → 4; F unlink after the join → 1; G no shutdown wake → 3; H no read deadline → 4; J reclaim an existing path before bind → 19. Earlier code: I serving faults uncaught → run aborted (thread death).
- VA-4 (code read, final code): the listener is closed only in `close-listener`, called by the start release after `unlink-if-ours`, and by `stop-control-socket` at step 6 after step 2's `unlink-if-ours`; after the thread starts, stop replaces the listener release. Holds on every path; the Opus review concurs.

### Review passes
- Sonnet (capsule-worker): sheet + ledger staleness (not stale; 100 PHASE-06 rows quoted) + scaffolding + 11 pure / 26 headless tests + fixture `t/fixtures/control-socket.lisp`. Reason: verbatim quotes and contract tests from EX-1..9 and the F-1/F-5 candidates. Ran one read-only `git diff --stat` against the brief. Two tests too weak (see Autonomy log).
- pi implement (deepseek-flash): control.lisp lifecycle + loop, main, perturbation rows; 44 requests, $0.10; green first time on the host.
- Opus (capsule-worker, read-only). Reason: user ruling — the socket's ownership and stop/rollback order are the trust boundary and RV-047's blocker. No blockers; 5 should, 5 nits; all fixed or deferred (Autonomy log).
- pi implement: review tests, 30 requests, $0.04 (flagged the brief's inert `let` around the bounds test; fixed by the orchestrator). pi implement: review code fixes, 26 requests, $0.04; green first time.

## PHASE-07 run (C6)

- Code commit 47904fb5 (bin/orrery, flake.nix, justfile, orrery.asd, t/control-headless.lisp, t/fixtures/bounded-process.lisp). record-delta `--commit 47904fb5 --force`. verify-vt PHASE-07: VT-1..3 PASS.
- VA-1: `wc -l bin/orrery` = 39; no command, query, type or line-format name in it (grep for contexts/windows/switch/attach/commands/focused: none).
- Red (control E, client absent): 18 client tests, 92 checks; 42 failed across 17 tests (all but the F-6 test, which runs the package). Sonnet's own first run (41 failed, exit 127) was confounded by a fixture bug it then fixed.
- VA-1 controls (bin/orrery mutated in place from a saved copy, restored by cmp; client tests only; baseline 92 / 0): A `socat -t` alone, no `timeout` → 3 failed (listen-queue-full); B ORRERY_TIMEOUT unchecked → 8 (grammar test); C closed-without-reply as ok → 2; D bare bin/orrery as ORRERY_CLI (F-6) → 2; F socat without `-t` (0.5 s default) → 2 (delayed reply); E client absent → 42. ORRERY_CLI unset → the F-6 test fails with its message (Sonnet run).
- VA-2 host gate: `just test` 4388 / 0; `just lint` 0 warnings (builds orrery-cli: shellcheck passes); `just integration` 779 / 0; `just style-independence` pass; full perturbation run (all 14 rows, ORRERY_CLI set) pass.
- Packaged run by hand: `env -i PATH=<empty> …/bin/orrery` reaches socat (exit 2 on a missing socket); the bare script fails at `jq: command not found`.

### Review passes
- Sonnet (capsule-worker): sheet + ledger staleness (41 rows) + 18 tests + fixture `run-bounded`. Reason: contract tests transcribed from EX-1..3 and the F-3/F-6 candidates. Tests sound on reading; every control red without strengthening.
- pi implement (deepseek-flash): bin/orrery, 21 requests, $0.026; self-tested against socat fake servers. Missed: literal `ERR: ` prefix.
- Review by the orchestrator (line count, names, errexit/nounset paths under writeShellApplication).

## PHASE-08 run (C6)

- Code commit 65f26f8d (README.md, § Control socket and the orrery CLI). record-delta `--commit 65f26f8d --force`. verify-vt PHASE-08: VT-1 PASS.
- Gate: README only; code tree identical to PHASE-07's gated tree. `just test` 4388 / 0; `just lint` 0 warnings.
- Review (orchestrator, every fact against its source): path/mode/directory rule from `default-socket-path`, `socket-path-problem`, `directory-problem`; error table from design § Error names; defun-vs-table note from design § Generations. Fixed: example symbols not on the facade, invented signature, exit-1 wording.
- pi implement (deepseek-flash): 18 requests, $0.016.
- **EN-1 and EX-2 / VH-1, pending: the human's.** No agent can pass it. To do: `just promote` (gate + integration on the commit, moves main and stable), restart orrery; add to `~/.config/river/init`, before orrery starts: `export ORRERY_SOCKET="$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock"` and `systemctl --user import-environment ORRERY_SOCKET`; install `orrery-cli` from this flake in the user profile. Then in the live session: `orrery contexts | noctalia dmenu | orrery switch-context -` makes the chosen context current; `orrery windows | noctalia dmenu | orrery attach-window -` attaches the chosen window; a cancelled picker changes nothing; record `time orrery contexts` here. Record "VH-1 passed/failed, date, what was seen" under this section.
- **VH-1 passed** (2026-12-06, user in the live session; recorded by the seat on the user's report). EN-1: `just promote` run by the user; orrery restarted on stable; socket `/run/user/1000/orrery-wayland-1.sock` mode 0600. River init exports ORRERY_SOCKET (added to the init's `vars`, so `dbus-update-activation-environment --systemd` imports it, in place of a separate `systemctl --user import-environment`); `orrery-cli` installed through home-manager (flakes `features/compositor.nix`). Seen: `orrery contexts`, `windows`, `commands` answer; the contexts picker switched to the chosen context; the windows picker attached the chosen window; a cancelled picker changed nothing. Latency: `time orrery contexts` 0.01 s (three runs, seat-measured against the live socket). Finding: the windows picker lists only ids (noctalia dmenu hides text after the tab) → ISS-014, not a VH failure.
- Seen at VH: 14 stale sockets `orrery-wayland-{2..15}.sock` in /run/user/1000, created 20:40–20:43; traced to `t/session-script.lisp` running `main` with the real runtime dir → ISS-015. The 14 files deleted with the user's assent.


## Audit (RV-059, 2026-12-06)

- Surface: b4c8677c in jj workspace `.worktrees/audit-sl011` (SL-012 active in the main copy). Baseline gate: test 4388/0 · lint 0 · integration 779/0 · style-independence pass.
- RV-047 F-1..F-6 verified by the raiser (user ruling); RV-047 done. ASM-003 confirmed validated. RV-050 left as waived (no findings, unconcluded; user ruling: not reopened).
- Delta registry re-recorded with post-rewrite ids (`record-delta --commit … --force`, all nine); PHASE-03 no longer sweeps 8 foreign commits.
- Audit patch, user's choices 2026-12-06: stop's join = max(2 s, read + write deadline) (F-3); `commands` `doc` is the whole docstring, new `summary` is its first line and feeds the line (F-5). Also: session-script tests put the socket at their own path (F-1, ISS-015); `just perturb` recipe, style-independence reuses it (F-9). Each new check red before its fix.
- Friction: the shared `start-bounded-socket` fixture defaults deadlines to 5 s, so with the derived join, tests about stop's 2 s join must state 1 s deadlines.
- Integration this time left no stray socket in /run/user/1000 before the fix (the leak needs a display number other than the live one, as in the perturbation run's parallel rows).
