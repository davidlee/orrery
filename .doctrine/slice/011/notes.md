# Notes SL-011: Control socket and orrery CLI: commands and picker queries over JSON lines

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-06 · design (reviewing, run revision 41) · 09d433bb

### Produced
- SL-011 scope (`slice-011.md`, rewritten against the decisions); research round 1 (`research/research.md`, gitignored; raw threads in `research/raw/`).
- `design.md`: twelve sections, materialised at run revision 41; 20 design-target selectors.
- Decisions: DEC-109, DEC-110, DEC-111, DEC-112, DEC-117, DEC-118, DEC-119, DEC-121 (110, 112, 119, 121 carry dated amendments from the Codex pre-pass and RV-047).
- ASM-003 (accept wake-up at shutdown). IMP-065 (focus-window by id, deferred). RSK-007 annotated (socket under lock).
- RV-047: design review, five rounds; all eight findings `fix-now` and verified by the raiser; concluded at revision 43.
- QUE-002 answered (originates); IMP-056, IMP-060 started.

### Learned
- mem.fact.orrery.layer-shell-startup-race (from the IMP-062 live check, same session).
- A design run orders `design.md` by section id; reorder by editing the file with its markers, then `doctrine design adopt` (candidate memory, not yet recorded).
- From RV-047, recorded in `design.md` only: a defun inside a lock form needs a top-level ftype declaim (F-4); socat's -t does not bound connect and 0/inf/1e309 mean no limit (F-3); sb-posix ctime is whole seconds (F-1); a closed listener frees its inode for reuse, so stop and rollback keep it open through the ownership check and unlink (F-1).

### Open
- RV-047 F-1 (probe) and F-2..F-6 (control) are transcribed onto phase exits (plan.md § Sequencing); the raiser (Codex) verifies each transcription now that `slice phases` has run.
- PHASE-01/EN-2: the orchestrator lands the flake change and reloads direnv before the first worker.
- ASM-003 untested until the first server phase.
- Governance revisions for reconcile: `design.md` § Governance changes for reconcile.
- Unanswered offer to the user: have `scripts/session` remove a stale socket (declined by default; see DEC-121 fourth-round amendment).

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

## Autonomy log

(phase · what · why · tier: decided / deferred / escalated)
