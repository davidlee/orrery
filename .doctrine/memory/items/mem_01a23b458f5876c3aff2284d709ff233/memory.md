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

Update 2026-12-05 (SL-008 preflight): `just lint` in the jail is no longer
reliable. The jail's `~/.cache` does not persist, so every lint compiles
vendored cl-wayland-client cold and fails: `lint: 4 warnings` (deferred
undefined `DESTROY-PROXY`), once a "compilation unit aborted" abort.
Reproduced on the host with an empty `XDG_CACHE_HOME`; warm runs give 0.
Until ISS-008 is fixed, treat jail lint as advisory and run host `just lint`
as the authority. `just test` still runs green in the jail.


Update 2026-12-06 (SL-012 preflight): `just lint` in the jail now fails outright (exit 127): since SL-011 PHASE-07 its first line is `nix build .#orrery-cli`, and the jail has no nix. Workers run the Lisp half directly: `CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//" sbcl --noinform --non-interactive --eval '(require :asdf)' --load scripts/lint.lisp` (ISS-008 cold-cache warnings on the first run still apply). The nix-build half (shellcheck of bin/orrery) is host-only. `just perturb` / `style-independence` are host-only too. Policy max is 60 requests per pi run.