# SL-002 orchestration sketch — PHASE-04, PHASE-06, PHASE-05

A working plan for the `/super-orchestrator` seat, to be changed as the run
learns. It is not a contract. The authority is plan.toml, design.md and the
commitment ledger. Written 2026-12-03, after PHASE-03 (commit 0c7d8fca).

```
seat (/super-orchestrator, Opus, reads hand-backs only)
  ├── charter A: PHASE-04  (sub-orchestrator)   heavy: new protocol global, reconcile, REPL API
  ├── charter B: PHASE-06  (sub-orchestrator)   dispatch; first real presses through bindings
  └── charter C: PHASE-05  (sub-orchestrator)   commands, docs, helper review; stops before VH-1
then: halt, morning report. VH-1 (manual check) and /audit are the human's.
```

Order is the plan's: 04 → 06 → 05 (05's EN-1 needs 06). There is no parallel
work: each phase gates the next.

## Standing facts (copy into notes § Implementation run at preflight)

- **Gates (host):** `direnv exec . just test`, `direnv exec . just integration`,
  `direnv exec . just lint`. `doctrine check gate` fails: there is no `gate`
  recipe (CHR-001), and PHASE-05 EX-5 forbids changing the justfile in this slice.
- **pi sandbox:** commands must start with `source .doctrine/state/dev-env.sh`.
  pi can run `just test` and `just lint`. It cannot run `just integration`,
  because headless river fails in the sandbox. Every integration run is the
  sub-orchestrator's (mem.fact.orrery.pi-sandbox-dev-env). pi has no
  python3, jj or direnv.
- **VCS:** jj, colocated. Commit with
  `jj commit -m "<msg>" <paths…>`, naming paths. Never `git stash` or
  `git checkout` (user rule). Never stage `.doctrine/state/`.
- **Other writers:** another session is shaping SL-003. It writes
  `.doctrine/slice/003/`, `.doctrine/backlog/`, `.doctrine/doctrine.toml`.
  This is normal. Leave those paths alone.
- **Phase boundary:** flipping to `in_progress` stamps HEAD. A foreign commit
  that lands after the stamp falls inside the phase range. For a phase with
  one commit: `doctrine slice record-delta 2 PHASE-NN --commit <sha> --force`.
  Then run `doctrine slice verify-vt 2`.
- **Negative controls:** sleep for more than 1 s between a mutation and the
  test run (mem.fact.orrery.asdf-mtime-negative-controls).
- **Lint** now counts FiveAM test-body warnings and deferred warnings
  (mem.fact.orrery.fiveam-load-time-compile-lint). A lint result of 0 can be
  trusted.
- **wtype:** `press` already passes `-s 100`. Any new wtype call must do
  the same (mem.fact.orrery.wtype-first-key-drop). Each VT name must be
  confirmed with `fiveam:run!` by name, because FiveAM prints names only on
  failure (see notes § PHASE-02 verification).
- **Exports:** export a symbol only when it has a user. Pending: `seat`,
  `seat-bindings` (PHASE-04), `request-close` (PHASE-05).
  `reap-removed-seats` stays internal.
- **Raiser acts** (review verify/conclude) need the user's explicit
  permission. Do not conclude an RV ledger unattended; leave it open and
  report it.

## Per-phase pattern (proved in PHASE-01..03)

1. `/phase-plan` lightly. Copy the ledger rows that cite the phase into the
   sheet: use python3 tomllib on `commitment-ledger.toml`, filtering on
   `satisfied_by` starting with `PHASE-NN`. Record the decisions the design
   leaves open as D1..Dn in the sheet. pi reads the sheet, so the sheet is
   the brief.
2. Contract tests: one fresh pi `implement` run writes them, red. Unit and
   integration tests can be written in parallel by separate runs on disjoint
   files. **Pre-wire the `orrery.asd` components yourself** (placeholder files
   containing only `in-package`), so parallel workers never edit the asd.
3. Read every test yourself. Each phase so far had at least one defective
   pi test: an inverted fixture, `=` on NIL, a `let` where the global value
   was meant, an assertion that could never pass. Check *why* each test is red.
4. Implementation: a fresh pi `implement` run, separate from the test
   author. It must not edit tests. Done means test and lint are green.
5. The sub-orchestrator runs all three gates, the integration suite and the
   negative controls (≥1 per contract), then records the results in notes
   § PHASE-NN verification, the pass log rows, and the harvest.
6. Commit, flip the phase to `completed`, run record-delta and verify-vt.

Cost so far: about $0.03–0.05 per pi run, and about $0.10 per phase in pi.

**Claude spawns** (each with its reason): Sonnet when a pi test task fails
twice, or for byte-exact contract transcription. Opus only to diagnose an
integration failure that two attempts missed. No GPT/Codex is planned. If
it is used, the CLAUDE.md model-list check comes first.

**Per-phase review:** a pi `judgement` run, fresh, given the phase diff,
EX/VT and design refs. Run it on PHASE-04 (a new subsystem with
protocol-ordering risk) and on PHASE-06 (concurrency and press-time
capture). Skip it on PHASE-05 (docs and wiring) unless a tripwire fires.
Findings go through `/feedback`. Anything out of scope goes to
`doctrine backlog new`.

## Charter A — PHASE-04 (1 phase; heavy)

Needs: `binding-plan` (pure L1), `reconcile-bindings` (L2, the only code
that creates or destroys binding objects), the bindings global in
`connect`/`run`, the asd protocol dependency move, `src/session/keymaps.lisp`
(update-keymap, bind, unbind, defkeymap), facade exports, and the unit and
integration tests.

What could go wrong:
- **ISS-002:** generated protocol systems fail on a cold cache unless
  their dependencies are already loaded. Moving
  `river-xkb-bindings-v1` from `orrery/tests` to `orrery` may trigger it.
  Run `just clean-bindings`, then the gates, as a cold-cache check. If it
  fails, look at ISS-002's notes before working around it. A workaround that
  changes vendor/ is out of bounds (PHASE-05 EX-5): escalate.
- **ISS-003:** the protocol must be loaded through orrery, never by name
  (mem.fact.wayland.protocol-reload-clobbers-handlers).
- **Protocol errors end the connection.** The reconcile order is destroy
  before create. The bindings global must be destroyed before the window
  manager proxy (VA-1).
- **keymap-survives-restart:** this assumes river accepts a second WM
  connection after `stop`. The fallback is stated in EX-5. If it is used,
  log it (decided tier) and record it in notes.
- `update-keymap` with orrery not running sets the variable directly (VT-3).
  Keys are parsed in the caller before anything is posted (DEC-013).
- The user's ruling (RV-003 F-2): `defkeymap` resets on reload
  (defparameter semantics). It does not seed once.
- Audit candidates carried from PHASE-02: keymap-bind accepts a NIL target;
  target-kind uses symbol-value. Leave both alone unless PHASE-04's API
  makes them reachable from `bind`. In that case: decide, log and add a test.

Verification: VT-1..VT-4, VA-1 (a grep over src/), VA-2.

## Charter B — PHASE-06 (1 phase)

Needs: `binding-of`, `press-binding` (captures the target at press time),
`run-target` (binds `*seat*`, skips a removed seat, warns on a keymap
target), and the `pressed` handler posting to the mailbox with no
request-manage. Uses the PHASE-03 recording command (`record-seat`,
`recorded-seats`, `with-recording` in t/headless.lisp).

What could go wrong:
- **Press-time capture (RV-003 F-1):** a rebind already queued when the
  press arrives must not change what the press runs. The unit test must
  interleave and must fail against a lookup done at run time. Run that
  negative control.
- **shift-binding-fires** is the plan's last unverified assumption (C-77):
  `wtype -M shift -k q` reaches the `(q, Super+Shift)` binding. If it
  fails, check the `-s 100` key drop first, then
  mem.fact.river.xkb-binding-matching. If the assumption is false, that is
  design drift: escalate. It is a recorded DEC-level assumption.
- **failing-command-is-contained** relies on run-contained (PHASE-03).
- **EX-4/VA-1:** no defmethod under src/ on a higher layer's generic.

## Charter C — PHASE-05 (1 phase; light, but has a human step)

Needs: `src/commands/commands.lisp` (spawn-terminal, focus-previous,
close-window, and `defkeymap *root-keymap*` with Super+Return, Super+Tab
and Super+Shift+q), the facade docstring, README.md and
.doctrine/project-orientation.md, the test-helper review (DEC-016), the
default-keys integration test, and the known gaps in notes (EX-6).

What could go wrong:
- **default-keys** depends on client-side focus after Super+Tab and after a
  close. River applies focus asynchronously, so the test must wait for the
  file contents rather than assume them.
- **The docs** must match design § Code impact for README and orientation
  (VA-1). pi drafts them; the sub-orchestrator reads them against the design.
- **The helper review:** refactor only where it pays. File leftovers to the
  backlog and record their ids in notes.
- **VH-1 is the human's** (a physical keyboard in `just nested`). The
  charter completes every other criterion, writes a VH-1 checklist into
  notes, and leaves PHASE-05 **in_progress** with VH-1 pending. It does not
  flip the phase to completed. The morning report names VH-1 as the human's
  next act, before `/audit`.

## Escalation tripwires specific to this slice

- Any change under `vendor/` or to the justfile (PHASE-05 EX-5).
- A new runtime dependency beyond the planned `river-xkb-bindings-v1`
  protocol system.
- A test that fails only under headless river and would need a seat
  arrival or removal to fix. That is a known gap (DEC-016): do not chase it.
- Contradicting DEC-003..DEC-016, ADR-003 or the F-2 ruling.

## Seat preflight still to run

1. quotient form probe: read and write forms; `just test` and `just lint`
   under dev-env.sh. Integration is known to be host-only (above). Nothing
   new is expected.
2. Background tasks are enabled (`CLAUDE_CODE_DISABLE_BACKGROUND_TASKS`
   unset): sub-orchestrator spawns notify. Spawn depth is unset (OK).
   Check the permission mode.
3. Write notes § Implementation run from "Standing facts" above, commit,
   then charter A.
