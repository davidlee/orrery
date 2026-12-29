# Evidence for SL-057: the two packages

What was run on the packages, with the means to run it again. The first part, "Headless evidence", is on the
final packages. What follows it, "How the packages came about", is PHASE-10's, on an earlier build.

## Headless evidence (PHASE-11, 2026-12-30)

All of it was made in one go by

    nix develop -c .doctrine/slice/057/run-evidence OUTPUT [STEP...]

which builds both packages from the commit it is on, runs what follows, and writes OUTPUT/summary.txt. It takes
15 minutes. OUTPUT was `.doctrine/state/slice/057/evidence/`, which is not committed; logs named here are there.
The commands are the script's functions, one for each step; packaging/README.md explains their variables.

| | |
|---|---|
| code | change tsmxkpvm |
| archive, SHA-256 | 9b6600984d2183df72ff04b6ababa58430659dc40f1f19b8832ba7777045195f, from `archive.py --revision` and from the flake, byte for byte the same |
| Arch package | arch-build/orrery-0.1.0-1-x86_64.pkg.tar.zst, 19,570,685 bytes, SHA-256 c56e4cdf5bfe62c2ab6c3ecefa08fa2bed737d31be8d7b67aa4cc90cdcabf1d5 |
| Nix package | /nix/store/fxz9q3aj8kg6s5n4vb0z8ny85z9r27qv-orrery-0.1.0 |
| Arch's versions | sbcl 2.6.11-1, river 0.5.2-1, foot 1.29.0-2, python 3.14.10-1, wayland 1.26.0-1, cairo 1.18.6-1, libxkbcommon 1.13.3-1 |
| Nix's versions | SBCL 2.6.9; river 0.6.0-dev, the pinned fork, and nixpkgs' 0.5.2, unpatched |

makepkg had no network but `lo`. The two file lists compare equal but for the six originals of Nix's wrappers.

### The source works with each River (EX-1)

The integration suite from the unpacked archive, with plain SBCL; FiveAM is Arch's cl-fiveam, or nixpkgs' sources:

| River | Tests | Checks | Failed | Skipped | Time | Log |
|---|---|---|---|---|---|---|
| the fork, 0.6.0-dev | 247 | 2102 | 0 | 0 | 21.5 s of 25 s | source_fork.log |
| nixpkgs' stock, 0.5.2 | 247 | 2055 | 0 | 5 | 19.6 s | source_stock.log |
| Arch's stock, 0.5.2-1, in the container | 247 | 2054 | 0 | 5 | 18.1 s | arch/integration.log |

The skips are the same five on both stock Rivers, each with the global it lacks:

| Global | Tests |
|---|---|
| river_axis_bindings_v1 | a-wheel-step-runs-the-command-of-its-direction |
| river_activation_manager_v1 | activation-places-a-held-window-in-the-spawns-context, a-held-window-is-not-released-when-its-wake-asks-for-nothing, spawned-foot-is-claimed-by-pid-and-a-stranger-is-released-by-its-wake |
| river_workspace_manager_v1 | bar-shows-contexts-and-its-activate-switches |

### The installed executable works (EX-2 to EX-4)

None of these is counted above, and no in-process test is among them.

| Run | Arch package, river 0.5.2-1 | Nix package |
|---|---|---|
| external cases, identity checked against the image | 26 tests, 376 checks, 0 failed, 0 skipped (with SBCL, which drives them) | the same, on the fork, and again on 0.5.2 |
| of which a mapped foot window | a-launched-session-maps-a-real-terminal | the same |
| image probes (test_image.py) | 14: 13 passed, 1 skipped (no SBCL here, nor a checkout) | 14 passed |
| the wrappers (test_packages.py, Wrapped) | none to test | 6 passed, on the fork |
| supervisor faults, shipped timings (test_installed_session.py) | 5 passed, 127 s | 5 passed, on the fork, 128 s |
| check of the paths named | 1 passed | 1 passed |
| stock wheel warning | 1 passed | 1 passed, on 0.5.2 |
| its control, a River with the protocol | skipped: no such River there | 1 passed, on the fork |

- **Skips:** test_a_module_that_is_not_bundled_can_be_required (the Arch package carries no SBCL modules) and
  test_a_river_with_the_protocol_says_nothing.
- **Faults (EX-3),** each a login of its own with the installed launcher, the executable beside it and real foot
  windows: an init of 45 s after managing ends with one start; three `(orrery:stop)` through slynk, each as
  soon as startup is complete, keep both windows, with four starts and no delay; five quits keep the window and
  cost nothing, and exit-session returns 0; an init that stops orrery ends the session at the third start,
  status 1; so do three crashes after managing, and three starts that hang, crash and hang, the hangs stopped at 30 s.
  The delays of 1 s and 5 s are read from the log and borne out by its times.
- **How far these are a login's:** dbus-update-activation-environment and systemctl are stand-ins, and River has no
  screen. No bus or user manager took part. For the hanging starts `--manager` names a script that runs the
  installed executable on a socket that never answers.
- **The wheel warning (EX-4)** is one line, which names the 12 shipped wheel bindings and the test's own
  (arch/session.log, nix_session.log).

### The build and the defaults (EX-5)

| | |
|---|---|
| warnings of the two cold builds | none from orrery's code. 17 in each from libraries in lib/ |
| "redefining ... in DEFMETHOD" | 48 in each, and the same 48 in a cold build of 67325553, before the slice (logs/p11-baseline-cold-build.log). POL-001 excludes load-time redefinition notices |
| lint, empty cache and home | 0 warnings |
| perturb, private home | all: pass |
| gate | 36414 and 489 checks; 91 packaging tests, 30 skipped as slow or for a package |
| integration, from the checkout | 247 tests, 2102 checks, 22.0 s of 25 s |
| package-test | 91 tests, 14 skipped: 7 for want of a Nix package, 7 for want of a named launcher |

### Repeats (EX-6)

The first run, on change tynyywro (archive 5c1691cb), failed Arch's suites: 177 checks for want of an
XDG_RUNTIME_DIR in the container and 2 for want of fd. Both were the container's; xvkovuxt supplies them, and all runs then
passed (archive 193b8d39). tsmxkpvm has the container take FiveAM from Arch in place of copied sources. Each of
the two changed the archive, so both packages were rebuilt and every run repeated; the tables have only the third.
The two stock runs differ by a check or so from one run to the next, probably because some tests check once for each event seen.
A later change to anything in the archive (CONTENTS in packaging/archive.py) needs the same.

# How the packages came about

Files named from here on are in `.doctrine/state/slice/057/packages/`. These packages are superseded: the
digests differ from the final ones, by tests, the containers, README and the Maintainer line.

## The packages (PHASE-10, 2026-12-29)

| | Arch | Nix |
|---|---|---|
| source | change kppuqmss | the same |
| archive, SHA-256 | 8de174b01ce8f299ff9a5e2417e8ad7b6c92a7488d6ff6455702455b7c4930c6 | the same, printed by its own build |
| package | orrery-0.1.0-1-x86_64.pkg.tar.zst, 19,562,956 bytes, SHA-256 ab3b18d0168dc2df6ab01019966173eeae787bdf7cfbdb9bb21bdfd6ecece4a5 | /nix/store/0fq80g5q8xn8z3iffhs0sba59gfnvl18-orrery-0.1.0, closure 1.3 GB |
| SBCL that built it | 2.6.11-1 | 2.6.9 |
| River | 0.5.2-1, stock | 0.6.0-dev, the flake's fork |
| other versions | foot 1.29.0-2, python 3.14.10-1, wayland 1.26.0-1, cairo 1.18.6-1, libxkbcommon 1.13.3-1 | the flake's nixpkgs |
| bin/orrery-wm | 62,169,664 bytes | 408,290,568 bytes (the wrapped file) |

The archive holds packaging/ and docs/, so any edit there changes its digest; .doctrine/ is not in it.

### How each was built

    python3 -B packaging/archive.py ARCHIVE --tree .        # in the development shell
    packaging/arch/containers build ARCHIVE OUTPUT          # makepkg, then namcap
    nix build .#orrery

- **Arch, with no network (EX-3).** The image, archlinux@sha256:ff915a70e9b20e35d4bd0b596df4d5955ad252c3df03b9fcc8f71890ea5ae334
  and the packages above, was made first. The container then ran with `--network none`: makepkg.log begins
  `network interfaces: lo`. makepkg ran as an ordinary user. Mounts: the archive, read-only, and the output
  directory.
- **Nix (EX-4),** in the build sandbox, each library a fixed-output fetch.
  `nix eval --json .#orrery.providedSessions` gives `["orrery"]`.
- **The other flake packages (EX-5)** (river, orrery-cli, orrery-project-files, orrery-project-for,
  noctalia-plugins, dev-tools) had the same derivations before and after, and build. scripts/promote and
  scripts/session are unchanged.

### The two file lists (EX-6)

`just compare-packages ARCH/usr NIX` exits 0: 549 files and 555. The six are the originals that Nix's
wrappers keep, listed by path in packaging/compare_packages.py. A file added by the PKGBUILD alone was
named, with exit 1.

### The probes of the installed image (EX-7)

| Package | Where | Result |
|---|---|---|
| Arch | `packaging/arch/containers probe PACKAGE ARCHIVE OUTPUT`: an image without SBCL or checkout; the package installed by `pacman -U` with no network | 14 probes, 13 passed, 1 skipped: other SBCL modules, which this package does not have |
| Nix | from the store, LD_LIBRARY_PATH unset (packaging/README.md, "The Nix package") | 14 passed, none skipped; `(require :sb-sprof)` is one |

- A package built without `!strip` builds, and then fails the probes and check-image: what is left is a
  bare SBCL. It was run on the tree before the last fix.
- The Arch image names 275 files below /usr/share/orrery/src/. All are installed but the ten generated
  bindings, as docs/session.md says, and packaging/release.lisp, which sets the build's registry and holds
  no definition.

### namcap

Twelve warnings, none on the build itself:

| Warning | Judgement |
|---|---|
| Missing Maintainer tag | true then; given since, and gone from the final namcap.log |
| river, foot, jq, socat, wayland, libxkbcommon, cairo "may not be needed" | needed: started as programs or loaded at run time |
| python3, sh, bash "uninstalled dependency" | python is a dependency; the shells are in base |
| clisp "uninstalled dependency" | the first line of four libraries' release scripts, installed as sources and never run |

makepkg warns that orrery-wm names $srcdir and $pkgdir. That is ASDF's record of the build and, probably,
the build's own command line. No text file and no definition's source names either (PHASE-10/VT-2).

### Governance (EX-8)

| Rule | The packages |
|---|---|
| DEC-119: the CLI is bin/orrery with jq, socat and coreutils wrapped in by the flake | the same script; wrapped so on Nix, on Arch jq and socat are dependencies. `orrery-cli` stays |
| DEC-383: contrib/noctalia is a noctalia path source; preview's tools first on its PATH, the inherited one kept; orrery not wrapped | share/orrery/noctalia is that directory without its tests; preview and follow wrapped so on Nix, optional dependencies on Arch; orrery not wrapped. `noctalia-plugins` stays |
| SPEC-009, Packaging: the same | agrees. Its text names only `noctalia-plugins`: the installed directory can be added at reconcile |

No mismatch. The four programs of the Nix package, run with an empty directory as PATH against a headless
River and a real foot window: orrery (windows, spawn-terminal), orrery-project-files (a listing),
picker/preview (a PNG of the window) and keys/follow (the snapshot event). With the client's environment
and a whole headless login, 6 tests, all passed (`test_packages.py -k Wrapped`).

### The runs on that source

gate: 36414 and 489 checks, 83 packaging tests, 23 of them skipped as slow or for a package. integration
on the fork: 247 tests, 2102 checks, 21.2 s of 25 s. perturb: pass. package-test: 83 tests, 7 skipped,
each for want of a Nix package. Lint on an empty cache: 0 warnings.
