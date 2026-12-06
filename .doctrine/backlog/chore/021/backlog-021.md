# CHR-021: Gate and suites need nix; jailed workers and orchestrators have none

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found 2026-12-07 while a jailed pi worker drove SL-015.

Evidence: the worker's jail (`~/flakes/agents/jailed-agents.nix`, jail.nix)
starts empty and binds only its closure; no `/nix/var/nix/daemon-socket`, no
full `/nix/store`. `just lint` ran `nix build .#orrery-cli` only so the
package's build would shellcheck `bin/orrery`, so the gate (`test` + `lint`)
could not run in the jail.

Decision (user, 2026-12-07, option 3 of three): keep the jail's confinement;
`lint` runs `shellcheck bin/orrery` directly (shellcheck joins the flake's
`tools`, so it is in the jail's closure). `integration` and `perturb` still
build the packaged client with nix: they need river too, and stay with the
orchestrator on the host. Rejected: binding the nix daemon into the jail (it
fetches and builds outside the jail, bypassing the offline profile).

Note: the jail picks up shellcheck only once its dev-tools closure is rebuilt.
A jail's fasl cache is usually cold, so the jailed gate also meets ISS-008.

## Widened (user, 2026-12-07): integration and perturb in the jail too

For jailed orchestrators. Evidence, in `jailed-shell` on clean code with a
stand-in client: river starts (the jail's XDG_RUNTIME_DIR is private and
writable); two blockers remained.

1. No nix, so no packaged client for EX-3's test. Fix: the flake's
   `orrery-run SCRIPT ARGS` (writeShellApplication over jq, socat, coreutils)
   sources SCRIPT; `orrery-cli` is `bin/orrery` under it, and the test runs
   the worktree's `bin/orrery` under `$ORRERY_RUN` (was `$ORRERY_CLI`, a nix
   build). `orrery-run` is in `tools`, so in dev-tools and the jail.
2. Bare `foot` runs `$SHELL`; the jail left it unset and its /etc/passwd
   names nologin, so test windows exited at once (0 windows in the tree).
   Fix: the justfile's `suite-env` sets `SHELL` to `sh` for integration and
   perturb, and `~/flakes/agents` envOptions now sets `SHELL` to the jail's
   zsh (its own check asserts it).

Verified 2026-12-07, rebuilt jailed-shell (no nix): `just lint` 0 warnings,
`just integration` 874/874, `just perturb` 16/16. Host: lint 0, integration
874/874; host perturb lost 4 of 16 to `AddSocketFailed` (wlroots' 32 socket
names used up by parallel rivers plus other sessions); rerun serially, pass.
