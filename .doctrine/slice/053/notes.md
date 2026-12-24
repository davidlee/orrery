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

## Autonomy log
