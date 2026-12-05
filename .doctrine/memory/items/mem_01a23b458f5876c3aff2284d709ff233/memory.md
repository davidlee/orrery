Quotient pi workers (`implement`/`read` profiles) run in a jail that mounts
only the `dev-tools` closure. A store path named only in an env string (e.g.
`WAYLAND_PROTOCOL_DIRS`) is not mounted unless it is in that closure.

Since 2026-12-05 (SL-007 preflight, commits tykkzrvy, zkvyqrwk) `flake.nix`
puts everything `projectEnv` names into `dev-tools`' `paths`
(nativeLibs, fonts, `wayland-scanner.out`, wayland-protocols, the fonts.conf
via linkFarm). With the forms rebuilt and re-approved (`quotient allow`):

- `just test` and `just lint` run green in the write form; no env script needed.
- `just integration` hangs (river never starts: no `XDG_RUNTIME_DIR`, no
  session bus). The orchestrator runs it on the host.
- `jj` is absent: pi never commits.

The old workaround `.doctrine/state/dev-env.sh` is obsolete.

When adding an env path to `projectEnv`, add its package to `dev-tools`
`paths` too, then rebuild the forms and approve them again.

Related: mem.fact.orrery.agent-shell-dev-env.
