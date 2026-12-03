Quotient pi workers (`implement`/`read` profiles) run in a sandbox that:

- has `sbcl`, `just`, `river`, `foot` on PATH, but no `direnv`, `python3`, `wtype` or `jj`;
- exposes only part of the Nix store: the `WAYLAND_PROTOCOL_DIRS` entries for
  wayland-scanner and wayland-protocols are missing, so `just test` fails with
  "Unable to locate protocol definition";
- has no `/run/user/<uid>`, so `just integration` fails ("Headless river did not start").

Workaround (SL-002 PHASE-01, 2026-12-03): `.doctrine/state/dev-env.sh` (gitignored)
exports `WAYLAND_PROTOCOL_DIRS` pointing at copies of the protocol XMLs under
`.doctrine/state/protocols/`, plus `LD_LIBRARY_PATH` and `XDG_DATA_DIRS` from
`direnv exec . env`. Briefs tell workers to `. .doctrine/state/dev-env.sh` before
`just test` / `just lint`. The orchestrator runs `just integration` itself.

Regenerate both after a flake update changes store paths. Widening the sandbox
instead needs the operator (`quotient allow` + server restart).

Related: mem.fact.orrery.agent-shell-dev-env.
