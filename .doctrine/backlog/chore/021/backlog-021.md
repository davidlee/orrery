# CHR-021: just lint shells out to nix build; jailed workers have no nix daemon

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
