# Notes SL-033: Event stream: external programs subscribe to WM events over the control socket

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design review: where it stands

Two passes, both concluded: RV-176, and RV-177, which the user asked for because
nobody independent had read RV-176's repairs. RV-177's last reader found nothing in
the final text. The user accepted the design on 2026-12-15, and it is locked.

Reading cannot settle two things, which stay with the delivery phase:

- the thread timing: its server tests;
- the keyboard after an unlock in a live session (ISS-039): the check by hand.

## Plan: where it stands

Nine phases, with a commitment ledger. Two plan reviews, both concluded with every
finding fixed in the plan: RV-178 (commitments) and RV-179 (sequencing). The design
did not change. What an executor should know first is in `plan.md` § Notes: the WM
without river, which file holds the `subscriber` struct, and the race that hides itself.

## Implementation run

Seat: `/super-orchestrator` (Opus), 2026-12-15, unattended. Working plan:
`orchestration.md` (not binding; the design and `plan.toml` outrank it). Charters
A to H as there; Codex `gpt-6.2-sol` checkpoints after D and F. Halt before `/audit`.

- **Main copy** (user ruling): `/home/david/dev/orrery`, no workspace. Other
  sessions may write here. `jj st` before every commit; commit by explicit path
  (`jj commit -m … <paths>`), source first, then `.doctrine`. Never `git stash` or
  `git checkout`, never bare `jj commit`, no rebase.
- **Dirty at preflight**: only `src/commands/commands.lisp`, the user's edits. Never
  commit, revert or reformat it.
- **Host gate** (authoritative), repo root, always `nix develop -c …`, output to a
  file: `just gate`, baseline 15854/15854, lint 0 warnings. `just integration`,
  baseline 1162/1162, 90 s. "Over its budget" lines are advisory. `just integration`
  and `just perturb` run on the host only.
- **pi forms** (probed 2026-12-15, `cwd` = repo root): `read` is read-only;
  `implement` writes the tree, and `just test` (15854/15854) and `just lint`
  (0 warnings) pass there, about 21 s together. Each run has its own, initially
  empty, Lisp cache, not the host's. **Two compiles at once inside one run break
  each other** (missing `core.fasl`, false style warnings): pi sends tool calls in
  parallel, so every brief says to chain `just test` and `just lint` in one bash
  call. Never run a host gate while a pi run is compiling or editing.
- **No form gaps.** No `nix`, no `XDG_RUNTIME_DIR`, no time zone data in pi.
- **Environment**: auto permission mode; background tasks enabled (a spawn wakes its
  parent when it ends); spawn depth unset.
- **The user's, not the run's**: PHASE-09 EX-4/VH-1, and landing (`just promote`,
  `main`, `stable`).

## Autonomy log

One line per envelope decision: phase, what, why, tier (decided / deferred / escalated).

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-15 · plan accepted by the user, ready to run (`orchestration.md`) · 78469e22

### Produced

- RV-177 — second design review pass
- DEC-305 — focus while the session is locked
- RV-178, RV-179 — plan reviews

### Learned

- mem.fact.river.layer-focus-kind-only — why the layer slot is never cleared by orrery

### Open

- ISS-039 — focus is not sent again after an unlock; the check by hand covers it
- IMP-156, IMP-159 — follow-ups outside the slice
