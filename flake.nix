# orrery: a river window manager — Zig host, Roc policy. Tools, for dev-envs (SPEC-003).
#
# The project states its tools and env. dev-envs builds the rest around them:
# five jails, quotient forms, and a shell with the shorthands jpi, jcl, jcx and
# jsh. So this flake names no jail, agent, form or gateway.
#
# dev-envs reads tracked files only: in this jj-colocated repo, `git add` new
# files the flake or tools need before nix can see them.
{
  description = "orrery: tools, for dev-envs";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = {nixpkgs, ...}: let
    # A river WM is Linux-only.
    systems = ["x86_64-linux" "aarch64-linux"];
    forAll = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

    # Roc 0.1.0, the first release of the Zig-based compiler. The official
    # binary is statically linked. Bump with the Zig platform template it
    # hosts against: both sides share the Roc platform ABI.
    rocRelease = {
      version = "0.1.0";
      assets = {
        x86_64-linux = {
          arch = "linux_x86_64";
          hash = "sha256-QPPkP3YtvxhZcgFzmm9kW63NBe2/nqNTgFxUU6kzbP0=";
        };
        aarch64-linux = {
          arch = "linux_arm64";
          hash = "sha256-Y1w4oBKP3HfP5PIl7NLiE+JPBP5l48y6/qXKIOBB0B8=";
        };
      };
    };
    roc = pkgs: let
      inherit (rocRelease) version;
      asset = rocRelease.assets.${pkgs.stdenv.hostPlatform.system};
    in
      pkgs.stdenvNoCC.mkDerivation {
        pname = "roc";
        inherit version;
        src = pkgs.fetchurl {
          url = "https://github.com/roc-lang/roc/releases/download/${version}/roc-${asset.arch}-${version}.tar.gz";
          inherit (asset) hash;
        };
        installPhase = "install -Dm755 roc $out/bin/roc";
      };

    # Libraries the host links via pkg-config; zig embeds their RUNPATH, so
    # binaries need no LD_LIBRARY_PATH.
    hostLibs = pkgs: with pkgs; [wayland libxkbcommon];

    # Every tool the project's gate needs. No agents, and no Doctrine: jails and
    # shells use the host's install (DEC-128).
    tools = pkgs:
      [(roc pkgs)]
      ++ (with pkgs; [
        just
        zig_0_17
        zls
        pkg-config
        wayland-scanner # pkgdatadir holds wayland.xml for zig-wayland's scanner
        wayland-protocols
        river # nested compositor for development; share/river-protocols
        foot # the terminal tinyrwm and friends spawn
      ]);

    # Set explicitly: dev-envs builds a buildEnv, so no setup hook populates
    # PKG_CONFIG_PATH.
    projectEnv = pkgs: let
      pcPackages = hostLibs pkgs ++ (with pkgs; [wayland-scanner wayland-protocols river]);
    in {
      PKG_CONFIG_PATH = pkgs.lib.concatStringsSep ":" [
        (pkgs.lib.makeSearchPathOutput "dev" "lib/pkgconfig" pcPackages)
        (pkgs.lib.makeSearchPath "share/pkgconfig" pcPackages)
      ];
    };
  in {
    packages = forAll (pkgs: {
      # What dev-envs builds its jails, forms and shell from.
      dev-tools = pkgs.buildEnv {
        name = "orrery-dev-tools";
        paths = tools pkgs;
        ignoreCollisions = true;
        passthru.devEnv = {
          env = projectEnv pkgs; # set in every jail, form and shell
          hostEnv = []; # names forwarded from the launch environment when set
        };
      };
    });

    # The fallback where dev-envs does not run.
    devShells = forAll (pkgs: {
      default = pkgs.mkShell (projectEnv pkgs // {packages = tools pkgs;});
    });
  };
}
