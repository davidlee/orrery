# Evidence for SL-057: the two packages

What was run on the final packages, with the means to run it again. Logs and files named here are in
`.doctrine/state/slice/057/packages/`, which is not committed. PHASE-11 continues this file.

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
| Missing Maintainer tag | true: the user's to fill in |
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
