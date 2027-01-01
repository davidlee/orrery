# orrery: a river window manager in Common Lisp (SBCL). Tools, for dev-envs.
#
# The project states its tools and env. dev-envs builds the rest around them:
# five jails, quotient forms, and a shell with the shorthands jpi, jcl, jcx and
# jsh. So this flake names no jail, agent, form or gateway.
#
# Editor tooling (SLY/SLIME) lives in the Emacs flake; SLY ships its own
# slynk, so the SBCL here needs nothing for it.
#
# dev-envs reads tracked files only: in this jj-colocated repo, `git add` new
# files the flake or tools need before nix can see them.
{
  description = "orrery: tools, for dev-envs";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.smut = {
    url = "github:davidlee/smut";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  inputs.kli.url = "github:kleisli-io/kli";
  # inputs.cairn.url = "github:kleisli-io/cairn";

  outputs = {
    nixpkgs,
    smut,
    kli,
    #cairn,
    ...
  }: let
    # A river WM is Linux-only.
    systems = ["x86_64-linux" "aarch64-linux"];
    forAll = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

    # Lisp systems from nixpkgs, preloaded into the ASDF registry. Systems
    # nixpkgs lacks are vendored under vendor/.
    sbcl = pkgs:
      pkgs.sbcl.withPackages (ps:
        with ps; [
          alexandria
          bordeaux-threads # locks in the shared project library (SL-053)
          cffi
          com_dot_inuoe_dot_jzon # JSON for the control socket (DEC-118)
          cxml # parses Wayland protocol XML
          fiveam
        ]);

    # river from the user's fork: upstream main plus river-axis-bindings-v1, the
    # wheel bindings upstream does not carry (IMP-064, IDE-033 § 9, RFC-005),
    # river-activation-v1, which forwards window activations to orrery
    # (SL-052), and a fix: river waits only once for a client that misses a
    # configure, not in every sequence (ISS-031). orrery builds its bindings
    # from copies of these protocols in protocols/, which a change of the
    # commit must bring up to date (protocols/README.md). The commit is the head
    # of the slow-clients branch, stacked on activation and axis-bindings, and is
    # tagged slow-clients-1, so a rebase of the branch cannot lose it. Its Zig
    # dependencies match 0.5.2's, so nixpkgs' zigDeps hash still holds. Re-pin
    # deliberately: rebase the fork, tag it, then change rev and hash.
    #
    # wlroots carries a local patch: a set_selection rejected for its serial
    # sends the client's source `cancelled`. Without it GTK clients keep
    # pasting their own stale clipboard (flakes ISS-032; upstream
    # gitlab.freedesktop.org/wlroots/wlroots/-/work_items/4180). Drop the
    # patch once upstream fixes it.
    river = pkgs:
      (pkgs.river.override {
        wlroots_0_20 = pkgs.wlroots_0_20.overrideAttrs (old: {
          patches = (old.patches or []) ++ [./nix/patches/wlroots-cancel-rejected-selection.patch];
        });
      }).overrideAttrs {
        version = "0.6.0-dev"; # versionCheckHook compares river -version
        src = pkgs.fetchFromCodeberg {
          owner = "davlee";
          repo = "river";
          rev = "10841dd07bb9830c9c1e1a0936177290ca8e3d5e";
          hash = "sha256-tDAOKi1HqnJlv6BvdS3wy7yHsRrVcQaJbPz8EgWGn38=";
        };
      };

    # Shared libraries CFFI opens at runtime by soname.
    # cairo draws WM chrome (tab bars, frames) into shm buffers (IDE-001).
    nativeLibs = pkgs: with pkgs; [wayland libxkbcommon cairo];

    # What each client program needs on PATH, stated once for the programs below
    # and for the orrery package's wrappers.
    clientTools = pkgs:
      with pkgs; {
        cli = [jq socat coreutils];
        projectFiles = [fd jq coreutils];
        preview = [grim imagemagick jq];
        follow = [socat];
      };

    # The fonts chrome text may name, pinned so jails (no host fonts) and the
    # host render alike. Hasklug is a placeholder for tab labels.
    fonts = pkgs: [pkgs.nerd-fonts.hasklug pkgs.nerd-fonts.proggy-clean-tt];
    fontsConf = pkgs: pkgs.makeFontsConf {fontDirectories = fonts pkgs;};

    # Every tool the project's gate needs. No agents, k mkgoand no Doctrine: jails and
    # shells use the host's install (DEC-128).
    tools = pkgs:
      [(sbcl pkgs) (orreryRun pkgs)]
      ++ [
        smut.packages.${pkgs.stdenv.hostPlatform.system}.default
        kli.packages.${pkgs.stdenv.hostPlatform.system}.default
        # cairn.packages.${pkgs.stdenv.hostPlatform.system}.default
      ]
      ++ (with pkgs; [
        just
        (river pkgs) # nested compositor for development; share/river-protocols
        foot # a terminal to spawn inside the nested river
        wtype # types keys into headless river in the integration tests
        wlr-randr # switches a headless river's outputs on and off (SL-058)
        grim # captures a headless river's outputs in a test (SL-058)
        socat # orrery CLI: talks to the control socket (SL-011)
        jq # orrery CLI: formats replies (SL-011)
        shellcheck # just lint: checks bin/orrery (CHR-021)
        luau # luau, luau-compile: the noctalia plugins' tests and lint (SL-042)
        fd # lists a project's files for the project file picker (SL-053)
        jujutsu
        git # packaging/archive.py: archives a revision, and its tests (SL-057)
        gnupatch # packaging/archive.py applies a pinned library's patches
        bubblewrap # packaging tests: build a release with nothing of the host's
        # packaging tests: nixpkgs' SBCL without the libraries of `sbcl` above
        (writeShellScriptBin "sbcl-bare" ''exec ${pkgs.sbcl}/bin/sbcl "$@"'')

        # agents want python
        python314
        pyright
        ruff
      ]);

    # Set explicitly: dev-envs builds a buildEnv, so no setup hook runs.
    # A name here that is for orrery alone is also stated in scripts/session,
    # or every client orrery spawns inherits it.
    projectEnv = pkgs: {
      LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath (nativeLibs pkgs);
      # fontconfig (via cairo, and foot) sees exactly these fonts.
      FONTCONFIG_FILE = "${fontsConf pkgs}";
      # The protocol XML of the river and the packages in this shell. orrery's
      # own bindings come from the pinned copies in protocols/, which are
      # checked against these; vendor/cl-wayland-client reads these for the
      # protocols only the tests use. Named here, not left to XDG_DATA_DIRS.
      WAYLAND_PROTOCOL_DIRS = pkgs.lib.concatStringsSep ":" [
        "${pkgs.wayland-scanner.out}/share/wayland"
        "${river pkgs}/share/river-protocols"
        "${pkgs.wayland-protocols}/share/wayland-protocols"
        "${pkgs.wlr-protocols}/share/wlr-protocols"
      ];
      # SLY's sources, whose slynk the packaging probes have the saved image
      # load (t/packaging/test_image.py), as a user's SLY install would be.
      ORRERY_TEST_SLY = "${pkgs.emacsPackages.sly.src}";
      # nixpkgs' river, unpatched, as most users have it: `just integration
      # stock` runs the suite on it (SL-057).
      ORRERY_STOCK_RIVER = "${pkgs.river}";
    };

    # A closure member of its own name, for what buildEnv cannot take as it is: a
    # source tree, or a second package with the same programs.
    underShare = pkgs: name: path:
      pkgs.linkFarm name [
        {
          name = "share/${name}";
          inherit path;
        }
      ];

    # The client's runtime (CHR-021): `orrery-run SCRIPT ARGS…` sources SCRIPT
    # (bin/orrery) as writeShellApplication runs its text, with the tools the
    # client needs on PATH. orrery-cli is bin/orrery under it; the integration
    # suite runs the worktree's bin/orrery under it, with no nix build.
    orreryRun = pkgs:
      pkgs.writeShellApplication {
        name = "orrery-run";
        runtimeInputs = (clientTools pkgs).cli;
        text = ''
          script=''${1:?usage: orrery-run SCRIPT [ARGUMENTS]}
          shift
          # shellcheck source=/dev/null
          . "$script"
        '';
      };

    # orrery.asd is the only place the version is stated.
    version = builtins.head (builtins.match
      ".*\\(defsystem \"orrery\"[^()]*:version \"([^\"]+)\".*"
      (builtins.readFile ./orrery.asd));

    # The release archive, byte for byte what `packaging/archive.py --tree .`
    # writes: that program says what it takes. The source leaves out what it
    # never takes, so that a commit of notes does not rebuild the package.
    archive = pkgs: let
      inherit (pkgs.lib) fileset;
      source = fileset.toSource {
        root = ./.;
        fileset = fileset.difference ./. (fileset.unions (map fileset.maybeMissing [
          ./.claude
          ./.doctrine
          ./.pi
          ./AGENTS.md
          ./CLAUDE.md
          ./flake.lock
          ./flake.nix
          ./justfile
          ./nix
        ]));
      };
      libraries = pkgs.linkFarm "orrery-libraries" (pkgs.lib.mapAttrsToList (_: pin: {
        name = baseNameOf pin.url;
        path = pkgs.fetchurl {inherit (pin) url sha256;};
      }) (fromTOML (builtins.readFile ./packaging/libraries.toml)));
    in
      pkgs.runCommand "orrery-archive" {nativeBuildInputs = [pkgs.python3 pkgs.gnupatch];} ''
        python3 -B ${source}/packaging/archive.py $out --tree ${source} --libraries ${libraries}
      '';

    # The installed window manager: the archive, installed by its own
    # packaging/install, then wrapped with what it needs.
    orrery = pkgs: let
      inherit (pkgs) lib;
      release = archive pkgs;
      tools = clientTools pkgs;
      libraries = lib.makeLibraryPath (nativeLibs pkgs);

      # Saves NAME, before a wrapper changes it, so that clients are given the
      # user's value (src/session/client-environment.lisp).
      save = name: ''[ "''${ORRERY_HAD_${name}+1}" ] || export ORRERY_HAD_${name}="''${${name}+1}" ORRERY_OLD_${name}="''${${name}-}"'';
      # wrapProgram's words for a variable of orrery's own, saved first.
      prefixSaved = name: value: ["--run" (save name) "--prefix" name ":" value];
      setSaved = name: value: ["--run" (save name) "--set" name value];
      # And for a program that starts no client, which need save nothing.
      onPath = inputs: ["--prefix" "PATH" ":" (lib.makeBinPath (lib.unique inputs))];
      wrap = program: words: "wrapProgram $out/${program} ${lib.escapeShellArgs words}";
    in
      pkgs.stdenv.mkDerivation {
        pname = "orrery";
        inherit version;
        unpackPhase = ''
          tar -xf ${release}
          cd orrery-${version}
        '';
        nativeBuildInputs = [pkgs.makeWrapper];
        buildInputs = [pkgs.bashNonInteractive pkgs.python3]; # for the shebangs
        # The saved Lisp heap is appended to the executable: stripping removes
        # it, and patchelf can corrupt it.
        dontStrip = true;
        dontPatchELF = true;
        # examples/ready keeps its #!/bin/sh: the user's copy must outlive this
        # build's shell.
        dontPatchShebangs = true;
        # The build's SBCL has no libraries of nixpkgs', only the release's.
        env.SBCL = "${pkgs.sbcl}/bin/sbcl";
        # The build opens them, and check-image starts the executable.
        env.LD_LIBRARY_PATH = libraries;
        dontBuild = true;
        installPhase = ''
          runHook preInstall
          sha256sum ${release}
          packaging/install $out
          ${wrap "bin/orrery-wm" (
            prefixSaved "LD_LIBRARY_PATH" libraries
            # Modules beyond the bundled ones, of the SBCL that built the image.
            ++ setSaved "SBCL_HOME" "${pkgs.sbcl}/lib/sbcl/"
            ++ prefixSaved "PATH" (lib.makeBinPath ([(placeholder "out") pkgs.foot] ++ tools.cli))
          )}
          ${wrap "bin/orrery-session" (prefixSaved "PATH" (lib.makeBinPath [(river pkgs)]))}
          ${wrap "bin/orrery" (onPath tools.cli)}
          ${wrap "bin/orrery-project-files" (onPath tools.projectFiles)}
          ${wrap "share/orrery/noctalia/picker/preview" (onPath (tools.preview ++ [pkgs.coreutils]))}
          ${wrap "share/orrery/noctalia/keys/follow" (onPath (tools.follow ++ [pkgs.coreutils]))}
          patchShebangs --host $out/bin $out/share/orrery/noctalia
          runHook postInstall
        '';
        passthru = {
          providedSessions = ["orrery"];
          archive = release;
        };
      };
  in {
    packages = forAll (pkgs: {
      orrery = orrery pkgs;

      # The river orrery is built against; the host's river session runs it
      # (flakes: features/compositor.nix), so the two cannot drift.
      river = river pkgs;

      # The orrery client clients invoke (SL-011, RV-047 F-6): bin/orrery under
      # orrery-run, which carries its tools, since a picker the compositor
      # starts lacks the dev shell's PATH. `just lint` shellchecks bin/orrery.
      orrery-cli = pkgs.writeShellScriptBin "orrery" ''
        exec ${orreryRun pkgs}/bin/orrery-run ${./bin/orrery} "$@"
      '';

      # The file picker's source (SL-053) with its tools, since a picker the
      # compositor starts lacks the dev shell's PATH. `just lint` shellchecks it.
      orrery-project-files = pkgs.writeShellApplication {
        name = "orrery-project-files";
        runtimeInputs = (clientTools pkgs).projectFiles;
        text = ''
          exec ${./bin/orrery-project-files} "$@"
        '';
      };

      # "Which project holds this directory?", for programs that are not Lisp
      # (ISS-081): zmux and Postal ask it when a session starts. It carries
      # sbcl and the project library's source, and nothing else of Orrery;
      # ASDF compiles the library into the caller's cache on first use. It
      # leaves here with the library, when that gets a repository of its own.
      orrery-project-for = pkgs.writeShellApplication {
        name = "orrery-project-for";
        runtimeInputs = [(sbcl pkgs)];
        text = ''
          export CL_SOURCE_REGISTRY=${pkgs.lib.fileset.toSource {
            root = ./.;
            fileset = pkgs.lib.fileset.unions [./orrery.asd ./projects];
          }}/
          exec ${./bin/orrery-project-for} "$@"
        '';
      };

      # The noctalia plugins, for a Home Manager / Nix user to pin as a
      # read-only path source. The wrappers prefix PATH and keep the inherited
      # one: preview also runs `noctalia msg wallpaper-get`, and the plugins run
      # orrery from noctalia's PATH (orrery-cli is deliberately not wrapped in,
      # DEC-383).
      noctalia-plugins = pkgs.runCommand "orrery-noctalia-plugins" {
        nativeBuildInputs = [pkgs.makeWrapper];
      } ''
        cp -r ${./contrib/noctalia} $out
        chmod -R u+w $out
        wrapProgram $out/picker/preview \
          --prefix PATH : ${pkgs.lib.makeBinPath (clientTools pkgs).preview}
        wrapProgram $out/keys/follow \
          --prefix PATH : ${pkgs.lib.makeBinPath (clientTools pkgs).follow}
      '';

      # What dev-envs builds its jails, forms and shell from.
      dev-tools = pkgs.buildEnv {
        name = "orrery-dev-tools";
        # Everything projectEnv names, so jails (which mount this closure,
        # not paths named only in env strings) can see it.
        paths =
          tools pkgs
          ++ nativeLibs pkgs
          ++ fonts pkgs
          ++ [
            pkgs.wayland-scanner.out
            pkgs.wayland-protocols
            pkgs.wlr-protocols
            (underShare pkgs "orrery-test-sly" pkgs.emacsPackages.sly.src)
            (underShare pkgs "orrery-stock-river" pkgs.river)
            # A file, and buildEnv takes directories.
            (pkgs.linkFarm "orrery-fonts-conf" [
              {
                name = "etc/fonts/fonts.conf";
                path = fontsConf pkgs;
              }
            ])
          ];
        ignoreCollisions = true;

        ## FIXME: these ain't gonna work on other machines

        passthru.devEnv = {
          env = projectEnv pkgs; # set in every jail, form and shell
          hostEnv = []; # names forwarded from the launch environment when set
          # Bound into every dev-envs jail: agents edit the live config.
          mounts = [
            {
              from = "$HOME/.config/orrery";
              to = "~/.config/orrery";
              mode = "rw";
            }
            {
              from = "$HOME/.local/src/river";
              to = "/workspace/river";
              mode = "ro";
            }
            {
              from = "$HOME/.local/src/noctalia";
              to = "/workspace/noctalia";
              mode = "ro";
            }
            {
              from = "$HOME/.local/src/xmonad";
              to = "/workspace/xmonad";
              mode = "ro";
            }
            {
              from = "$HOME/.local/src/umbriel";
              to = "/workspace/umbriel";
              mode = "ro";
            }
            {
              from = "$HOME/.local/src/xmonad-contrib";
              to = "/workspace/xmonad-contrib";
              mode = "ro";
            }
          ];
        };
      };
    });

    # The fallback where dev-envs does not run.
    devShells = forAll (pkgs: {
      default = pkgs.mkShell (projectEnv pkgs // {packages = tools pkgs;});
      # TODO make git print a message to use jj
    });
  };
}
