# CHR-017: Run against river main: pin it in the flake for river-workspace-v1

Prerequisite of IMP-062. river-workspace-v1 is on river main only (182fd6e,
fixed f2be3c4, 2026-12-05); the flake's nixpkgs river is 0.5.2.

## Sketch (2026-12-06)

In `flake.nix`, one `river` binding used everywhere the flake now names
`pkgs.river`:

```nix
river = pkgs: pkgs.river.overrideAttrs (old: {
  version = "0.6.0-dev";            # versionCheckHook compares -version
  src = pkgs.fetchFromCodeberg { owner = "river"; repo = "river";
                                 rev = "f2be3c4…"; hash = …; };
  zigDeps = old.zigDeps.overrideAttrs { outputHash = …; };   # or refetch
  postInstall = old.postInstall + ''
    install -Dm644 protocol/river-workspace-v1.xml \
      $out/share/river-protocols/stable/river-workspace-v1.xml
  '';
});
```

Verified (river main build.zig, build.zig.zon): same wlroots 0.20 and the
same Zig dependency set shape; version string `0.6.0-dev`; the install
list omits river-workspace-v1.xml, hence the postInstall copy.

Done when: `just gate` and `just integration` pass on the pinned river.
Perturbation run not needed: the river version does not bear on config
independence (POL-002 binds slices).

## Risks

- river-workspace-v1 is not installed upstream: not yet a published API;
  expect churn until a tag. Re-pin deliberately.
- The user's session river (outside this repo) must match for live use.

## Done (2026-12-06, sketch agreed in session)

`flake.nix`: a `river` binding overrides nixpkgs' river with main at
f2be3c4 (`0.6.0-dev`), and copies `river-workspace-v1.xml` into
`share/river-protocols/stable/`. Both the tools list and
`WAYLAND_PROTOCOL_DIRS` use it. Differs from the sketch: no `zigDeps`
override, since main's Zig dependency hash equals 0.5.2's (verified by
build).

Verified in the refreshed dev env: `river -version` → `0.6.0-dev +xwayland`;
gate 3999/0, lint 0; integration 514/0.

Still outside this repo: the user's session river (NixOS config) must move
to the same pin before IMP-062 can be seen live.
