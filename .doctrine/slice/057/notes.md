# Notes SL-057: Install without Nix: a standalone orrery on stock river, packaged for Arch

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-29 · plan complete, ready for PHASE-01 · see git log

### Produced
- SL-057 design locked at revision 57. RV-317 concluded at 332a6620.
  All eleven verifications cover design text only.
- DEC-508 through DEC-516. IMP-264 and IMP-268 captured separately.
- The plan, and commitment-ledger.toml. RV-318 (commitments) and RV-319
  (sequencing) concluded; their verifications cover plan text only.
- DEC-514 amended 2026-12-29 (user): messages go through noctalia when available.

### Learned
- DEC-512, DEC-513 — readiness, restart limits and hook ownership.
- DEC-514 — compositor lock confirmation and delayed fallback.
- DEC-515 — separate installed executable and source suite evidence.
- RV-319 F-2 — a Nix store copy hard-links equal files, which changes a tar's bytes.
- RV-319 F-7 — docker's default seccomp profile refuses namespaces.

### Open
- RV-317's five obligations are criteria now: F-1 PHASE-05/EX-4, F-2 PHASE-05/EX-5,
  F-3 PHASE-05/EX-6, F-5 PHASE-07/EX-3, F-6 PHASE-08/EX-6.
- The user judges the look of orrery's own message at PHASE-06/VH-1.
- For reconcile: PRD-003 OQ-5, ADR-001, DEC-001, SPEC-001, DEC-426, SPEC-010, DEC-453,
  and the commitment ledger's variances.

## Implementation run

Set down at planning, 2026-12-29. The seat's preflight adds to this section.

- **Workers (user, 2026-12-29):** Anthropic models only for SL-057. No pi, no
  quotient. Nothing was said of Codex.
- **Workspace:** the jj workspace of PHASE-01/EN-1, not the default one: other
  sessions work there. .doctrine/state is gitignored, so phase status and sheets
  live in the copy in that workspace.
- **The host shell belongs to the user's live desktop.** Its WAYLAND_DISPLAY,
  XDG_RUNTIME_DIR and DBUS_SESSION_BUS_ADDRESS are the live session's. The
  supervisor publishes to D-Bus and the systemd user manager, and clears values at
  teardown. Any run of it on the host (PHASE-05, PHASE-11) therefore has a private
  runtime directory and either stand-ins for dbus-update-activation-environment and
  systemctl or a private bus and no user manager. Never the live ones.
- **Not in the run:** scripts/promote, moving `stable`, loading anything into the
  live session, publishing, pushing.
- **Not established:** the gate and integration suite were not run at planning.
  PHASE-01/EN-2 is the baseline.
- **The workspace starts from a merge** of the plan's line and main 11f3607f, so the
  grid layout (IMP-256) is already in it. The rebase the handover expected is not
  needed unless main moves again. Landing is fast-forward only.

### User rulings before the run, 2026-12-29

- **PHASE-06/VH-1:** the look of orrery's own message is provisional. Finish
  everything else in PHASE-06, leave VH-1 open, and take PHASE-06 as complete for
  PHASE-07/EN-1 and what follows. The user judges it later; do not record it as
  accepted.
- **PHASE-12 runs unattended:** the Arch download and a VM window on the user's
  desktop are allowed. PHASE-12/VH-1 stays open for the user, and the guest is kept.
- **Network:** the planned downloads are allowed: pinned Lisp sources (PHASE-03),
  Arch packages and images (PHASE-10 to PHASE-12), Nix build inputs. Any other
  outward reach still halts the affected work. Nothing is published or pushed.

### Baseline, 2026-12-29 (PHASE-01/EN-2)

At 67325553, before any SL-057 code: `nix develop -c just gate` green (35903 and 488
checks, lint 0 warnings); `nix develop -c just integration` green (237 tests, 2044
checks, 19.7 s of a 25 s budget).

### PHASE-01, 2026-12-29: open, blocked on the drift check

Committed as 22ab12935: protocols/, the search order, `rebuild-interfaces`
(vendor/cl-wayland-client/core.lisp), READMEs. EX-1, EX-2, EX-4, EX-5, VT-1, VT-2 met.

- **Not met: EX-3, VT-3**, so EX-6 holds only for the gate without the drift check.
  Auto mode's permission check denied the worker's command that would have created
  scripts/protocol-drift and t/packaging/test_protocol_drift.py and added
  `protocol-drift` and `packaging-test` to the gate. Nothing of it was written, and it
  was not tried another way. protocols/README.md and a flake.nix comment already
  describe the check.
- **Evidence (VA-1):** gate green (35931 and 488 checks, lint 0 warnings); integration
  green (237 tests, 2044 checks); lint on an empty XDG_CACHE_HOME 0 warnings; system
  orrery built on an empty cache with WAYLAND_PROTOCOL_DIRS empty and both XDG data
  variables at /var/empty. The ten files were compared with the shell's by hand: equal.
- **Mutations:** protocols/ last in the roots, a rebuild that fills before all structs
  are allocated, and a reload that allocates again each fail their test.
- The cold build prints undefined DESTROY-PROXY warnings from vendor/: ISS-047, known.
- plan.toml PHASE-03/EX-6 names the packaging recipe `package-test`; use that name for
  the drift tests' recipe too, not `packaging-test`.

## Autonomy log

- PHASE-01: reloading after a rebuild is shown on viewporter, which has no events, so
  that no handler of orrery's is replaced (tier: decide).
- PHASE-01: the cold-cache test's child now has no protocol in its environment, so EX-2
  has a permanent test (tier: decide).

### User ruling during PHASE-01, 2026-12-29

- **Drift check:** auto mode denied the command that wrote it; the user then approved
  creating scripts/protocol_drift.py and t/packaging/test_protocol_drift.py, and adding
  their recipes to the justfile and to `just gate`.
- The user promoted this line while PHASE-01 was open, and rebased it: commit ids
  written before 18:39 that day are superseded; change ids still hold. main and stable
  may again be set on this workspace's head. Before editing, look: if a bookmark is on
  `@`, run `jj new` first, or the edit carries the bookmark with it.
