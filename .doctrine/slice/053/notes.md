# SL-053 notes

## Design review, 2026-12-24

RV-302 is concluded with all fourteen findings verified. Orrery.93 reviewed the current materialised sections. The reload/exports seam, picker resolution, startup reporting, migration compatibility and specification ownership were examined across the initial pass and repairs. The final focused check verified REV-057's shared-state clarification without changing design.md. No further design pass is needed for this version. The design has not been implemented, so the plan must retain the independent library, concurrent reload and staged publication witnesses, application argv/cwd tests, and paired deployment check. REV-057 requires separate user approval and application before the implementation phase that depends on its handoff.

## Plan, 2026-12-24

The user approved REV-057; it is applied to ADR-002 (70a728ab). The flake's SBCL has bordeaux-threads (6a715fff). The plan has eleven phases. The plan reviews RV-303 (commitments) and RV-304 (sequencing) are concluded with all ten findings verified. Two things an implementer must know first: how names may land while the personal config is unmigrated (plan.md, Keeping main promotable), and the choices made where the design was open (plan.md, Choices the design leaves open).

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-24. Read this before starting a phase.

- **Where.** jj workspace `sl-053` at `/home/david/dev/orrery/.worktrees/sl-053`, based on 84884111. All edits, builds and doctrine commands for this slice run there. The default workspace (`/home/david/dev/orrery`) belongs to other sessions (SL-054, SL-055): never write to it. Phase sheets and phase status live in this workspace's own `.doctrine/state/`.
- **Workers (user ruling).** Anthropic subagents, not pi. No quotient runs; no form probe was made.
- **Version control is jj**, never git for writes. Commit by path: `jj commit <paths> -m …`. Do not move `main` or `stable`, promote, push or rebase; landing is the user's. `doctrine` and `.doctrine` commits are separate from code commits.
- **Host gate.** From the workspace root: `nix develop -c just gate` (about 40 s), `nix develop -c just integration` (about 20 s, budget 25 s), `nix develop -c just perturb`, `nix develop -c just check-config`. The inherited shell is stale and its `CL_SOURCE_REGISTRY` names the default checkout, so a bare `sbcl` tests the wrong source; go through `just`, which sets it.
- **Baseline at 84884111.** gate, integration (220 tests, 1637 checks) and check-config pass. perturb was not run.
- **New doctrine ids** are minted from this tree only and can collide with other workspaces. Highest ids on any head at the start: ISS-076, IMP-236, CHR-054, RSK-016, IDE-041. Before minting, compare every head; otherwise leave the item in the Autonomy log for the seat.
- **Never** reload or restart the live session, or run a nested session on the user's desktop.
- **Personal config is in git (user ruling, 2026-12-24).** `~/.config/orrery` is tracked by the repository at `$HOME` (a sparse checkout), so PHASE-10 needs no separate backup: this waives the backup in PHASE-10/EN-2, and git history is the rollback copy. Before the first edit, check that every file to be changed is tracked and clean, and record the commit to roll back to. Commit there with git, by explicit path only (`git commit <paths>`); never `git add .`, never push.
- **Exception: `projects.local.lisp`** (the private declarations) is not tracked, so git cannot restore it. PHASE-10 only copies from it and never edits, moves or deletes it. Do not commit it, or its copy at the new path, to any repository without the user's word.
- **PHASE-11 is outside this run**: it needs the user's promotion and restart.

### PHASE-01, done 2026-12-24 (0eba5061)

- **Evidence (VA-1).** Entry baseline as above (EN-1). `nix develop -c just gate` green: 31150 unit checks, 269 in `orrery/projects-tests`, 0 lint warnings. A probe of 29 mutants of the library, one per rejection and rule, left no survivor.
- **Wiring.** `orrery/projects` depends on `com.inuoe.jzon` and `bordeaux-threads`; `orrery` depends on it. `just test` runs `orrery/projects-tests` in a second process; `scripts/lint.lisp` counts both systems.
- **Names added to the design's API:** `native-pathname (text &key directory)`, which every probe and file operation uses; `declaration-error` with readers `-record`, `-field`, `-problem`, `-other-record`.
- **Library internals:** `build-snapshot (thunk generation)` is the one builder, `publish-snapshot (snapshot registry)` the one way to install.
- **Trap.** `doctrine slice phase --status completed` and `record-delta` write `boundaries.toml` in the default checkout unless this workspace has its own under `.doctrine/state/slice/053/`. It now has one. Completing PHASE-01 left one row in the default checkout's copy; this workspace's row is the right one.
- The unit suite reports about 10.8 s against its 5 s budget; whether that predates the slice was not measured.

## Autonomy log

- PHASE-01: an option given as NIL counts as absent, except `:active`; the design is silent (decided).
- PHASE-01: a query given an unusable path signals an error rather than answering no match; the design rejects such paths without naming a form (decided).
- PHASE-01: `declaration-error`, its readers and `native-pathname` are exported beyond the design's list, for the host and later phases (decided).
- PHASE-01: seeded this workspace's own delta registry so that phase commands stop writing to the default checkout (decided).
