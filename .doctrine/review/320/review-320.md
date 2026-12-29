# Review RV-320 — reconciliation of SL-057

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

**Surface reviewed:** main at 10b241a0, in the jj workspace `.worktrees/sl-057`, which
holds the phase state. The code is that of 0f444f65, the last change to any file of the
release archive; what follows it is `.doctrine` only.

Lines of attack:

1. **The session's end.** Every way out returns to the greeter, and no healthy session is
   ended (design, Session supervision; DEC-512, DEC-513).
2. **Nothing of the builder in the image,** and nothing of the launcher in a client.
3. **One archive, two packages.** The evidence is of the bytes that this tree makes.
4. **The new self-wakes.** One service, decisions on the WM thread only (ADR-002, ADR-003,
   DEC-453), and only river's word that the session is locked (DEC-514).
5. **Stock river.** What it lacks is reported (REQ-045) and tests are skipped by name.
6. **Scope.** What was touched against what was declared, and the text left behind.

## Synthesis

**The slice does what it set out to do.** All twelve phases are complete, every `VT` passes
`slice verify-vt`, and the user accepted both human checks (PHASE-06/VH-1 "for now",
PHASE-12/VH-1).

What this audit ran itself, on 10b241a0:

| Check | Result |
|---|---|
| `just gate` | green |
| `just integration`, the fork | 247 tests, 2102 checks, 0 failed, 20.9 s of 25 s |
| lint on an empty cache (POL-001) | 0 warnings |
| `just perturb` (POL-002) | pass |
| the release archive, made again from this tree | SHA-256 89f8c75a…90f2, the digest in evidence.md |
| the kept Arch package | SHA-256 f5699cb5…838e, the digest in evidence.md |

The last two tie the recorded evidence to this code. The package builds, the stock-river
suites and the guest login were **not repeated**: they are taken from evidence.md, whose
`summary.txt` agrees with it where the two were compared.

The source outside t/ and docs/ was read against the design. The supervisor's limits,
delays, shutdown order and publishing match it. The image's start restores each piece of
state that notes.md lists. A phase of the lock is known by its attempt's identity, so a
late timer or reply does nothing. No defect was found in these.

**Conformance.** 80 paths are undeclared: 8 are bookkeeping, and 72 follow from phases the
plan states. It is a design table that was not kept up, not scope creep (F-4).

**Consciously accepted**

- **A garbled ready line** can stop a healthy orrery 30 s after it starts (F-1). It was
  measured as rare even when forced, windows survive it, and it predates the slice
  (RSK-016). A repair would change the archive, and so the packages the guest was
  observed with. It is the first thing to repair after the slice.
- **The literal 1** in the supervisor mode, which nobody reads (F-2).
- **After a supervisor is killed outright,** the published variables stay until the user
  manager ends or another login overwrites them.

**Not shown by any evidence:** a NixOS login, a display manager other than SDDM, real
graphics hardware, more than one monitor.

**For whoever closes:** phase state is gitignored and only this workspace has it. In the
primary checkout every phase reads "planned" and conformance "incomplete". Reconcile and
close here, then land by fast-forward.

## Reconciliation Brief

### Per-slice (direct edit)

- **design.md, First login with stock River** (F-9): a missing tool is shown through
  noctalia when its client succeeds, else by orrery's own message; lock messages always by
  the latter (DEC-514 amendment). The "Screen still unlocked" text also shows when only
  swaylock is missing at the fallback (C-88). Sharing the screen through
  xdg-desktop-portal-wlr needs a menu program.
- **design.md, One release archive** (F-9): the protocol comparison is `just
  protocol-drift`, in the gate, not CI (C-47). The Nix build makes the archive from the
  same tree and pins; the digests are compared (C-96, C-97).
- **design.md, Session supervision** (F-9): a failed session exits 2, never 1, and why.
- **Selectors, the change that conformance reads** (F-4): `doctrine slice selector rm` of
  `src/wm/chrome.lisp`; `add`, as design-target, of `.gitignore`, `ruff.toml`,
  `docs/architecture.md`, `docs/layout.md`, `projects/packages.lisp`,
  `scripts/protocol_drift.py`, `scripts/release-suite`, `scripts/session`,
  `src/commands/{file-actions,projects}.lisp`,
  `src/model/{contain,handoff,keymap,lock,wakes}.lisp`, `src/packages.lisp`,
  `src/session/{client-environment,control,lock,programs,reports,wake-service}.lisp`,
  `src/wm/{paint,wm}.lisp`, `t/**`, `vendor/cl-wayland-client/core.lisp`. The braces
  are shorthand here: add one path at a time.
- **design.md, Code impact** (F-4): the same list in its table, as the selectors' mirror.

### Governance/spec (REV)

- **SPEC-001** (F-6) → REV modify: the wake service in place of the ticker, the motion
  handoff and `arm-wake`, in the source anchors, the prose, the failure table, start, stop
  and the requirement that lists shared state; `wake-at` and `call-at`; the anchor
  src/session/ticker.lisp to src/session/wake-service.lisp; `run-session` as the one caller
  of the stale-socket removal; `startup-complete`; the client environment's saved pairs.
- **SPEC-010** (F-7) → REV modify: the on-screen message, key kind `:message`, raised above
  the outlines, no tier's chrome, its style fallback, and its end by a wake.
- **SPEC-009** (F-7) → REV modify: Packaging names share/orrery/noctalia of both packages;
  a missing program is reported on screen and refused.
- **PRD-002** (F-7) → REV modify: "ticker" becomes "wake service"; add "on-screen message",
  told apart from the mailbox's "message".
- **PRD-003** (F-7) → REV modify: OQ-5 and Scope: orrery is packaged for Arch and Nix from
  one archive; third-party extensions stay out.
- **PRD-001** (F-7) → REV modify: orrery's own message is the fallback when no notification
  can be shown; notifications stay other programs'.
- **ADR-001** (F-7) → REV modify: bindings are generated from protocols/, which the gate
  compares with the development shell's river.
- **REQ-002, REQ-047** (F-10) → record coverage, then REV status active, if the user agrees
  that the evidence in F-10 meets every criterion.
- **REQ-045** (F-5, F-10): no status change. Its second criterion waits for IMP-271.

### Decisions (a dated amendment in the body; REV rows cannot target a DEC)

- **DEC-001, DEC-426** (F-7): as ADR-001, and as SPEC-001's `run-session`.
- **DEC-512** (F-7): the log's path is `$XDG_STATE_HOME/orrery/session.log`; a failed
  session exits 2.
- **DEC-513** (F-7): the hook's path is `$XDG_CONFIG_HOME/orrery/ready`.

### Needs the user first

- **F-8:** no spec owns the supervisor, the saved image, the packages or the lock. CLAUDE.md
  makes that a cue to ask the user about `/spec-coverage-assessment`. A new spec, or
  SPEC-001 taking some of it, is that assessment's answer, and not decided here.

## Reconciliation Outcome

Every item of the brief is resolved, 2026-12-30. The user approved the wording, the coverage
assessment and the two statuses together (reply "yes").

### Direct edits applied

- design.md, First login with stock River, One release archive, Session supervision, and
  Verification's line on the Nix archive, which said the same: as the brief has it (F-9).
- Selectors as listed, and the Code impact table as their mirror (F-4). Beyond the brief,
  `t/headless.lisp`, `t/run-suite.lisp` and `t/packaging/**` were removed: `t/**` holds them,
  and conformance counted them as undelivered. It now lists none undelivered, and as
  undeclared only backlog items, notes and the evidence script.
- The locked design run was not touched. The direct edits are not in it, and `design adopt`
  was not run.

### REVs completed

- REV-071 (`reconcile-sl-057`): done. SPEC-001 and REQ-027 (F-6); SPEC-009, SPEC-010, PRD-001,
  PRD-002, PRD-003 and ADR-001 (F-7); REQ-002 and REQ-047 active, with coverage recorded as an
  agent's attestation (F-10). REQ-045 is unchanged (F-5, IMP-271).
- Not in the brief, found while drafting and approved by the user: ADR-002 and SPEC-003 still
  described the ticker and the hold timer. In the same REV.

### Decisions amended

- DEC-001, DEC-426, DEC-512, DEC-513 (F-7).

### Settled by assessment

- F-8: the coverage census is in IMP-272. It proposes one container spec, "The installed
  session", and a section of SPEC-001 for the lock and reports. They are written there, after
  this slice.

### Follow-up and tolerated

- F-1: follow-up, RSK-016. F-2: tolerated, to go with RSK-016's repair. F-3: fixed in the audit.
