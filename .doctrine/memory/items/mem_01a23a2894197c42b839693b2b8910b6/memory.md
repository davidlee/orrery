# Nix sbcl: CL_SOURCE_REGISTRY must not end in a colon

The `sbcl.withPackages` wrapper prepends its own entries and ends them with
`::` (inherit the default configuration). If ours also ends in `:`, ASDF sees
two inherit markers and fails on first system lookup:

    Only one inherited configuration allowed: "/nix/store/...//::/home/.../orrery//:"

- Use `CL_SOURCE_REGISTRY="$PWD//"` (`//` = search the tree), no trailing colon.
- Set in `justfile` (for `just` recipes and jails) and `.envrc` (for SLY via direnv).
