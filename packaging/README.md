# Packaging

| File | What it is |
|---|---|
| `archive.py` | writes the release archive |
| `libraries.toml` | the pinned Lisp libraries; its header describes the fields |
| `licences/` | texts for the libraries that ship none |
| `release.lisp` | the ASDF registry of an unpacked release |
| `orrery_session.py` | the login session supervisor, installed as `orrery-session` |
| `build-image` | builds the executable from an unpacked release |
| `build-image.lisp` | the build's steps, up to the save |
| `image.lisp` | what the executable does at each start |
| `check-image` | fails an executable that does not start as Orrery |
| `install` | builds and installs a release; the one list of what a package holds |
| `orrery.desktop` | the login session's entry, a template |
| `compare_packages.py` | fails two installed packages that differ |
| `PKGBUILD` | the Arch package |
| `arch/` | builds and probes it in Arch containers |

## The release archive

    just release-archive OUTPUT [--revision REV | --tree DIR] [--libraries DIR]

It takes the committed tree of `HEAD` or `REV`, or a plain source tree. It
prints the digest and `OUTPUT`. The same tree gives the same bytes.

Without `--libraries` the library files are kept in
`$XDG_CACHE_HOME/orrery/libraries` (default `~/.cache/...`) and fetched into it
when missing. With it nothing is fetched: each file is there under the last
segment of its URL.

The archive is an uncompressed tar with one top directory:

    orrery-VERSION/       VERSION is :version of system orrery
      orrery.asd src/ ... what the build, the installer and the suites need
      lib/NAME/           each library, patched
      licences/COMPONENT/ every licence text, for the installer to copy

What is taken from the tree is `CONTENTS` in `archive.py`. A file that the build
or a suite reads from anywhere else belongs in that list.

To build from the unpacked archive, load `packaging/release.lisp` in an SBCL
without site or user files, then load system `orrery`.

## The executable

    packaging/build-image OUTPUT SOURCE-DIRECTORY
    packaging/check-image EXECUTABLE

Run `build-image` from an unpacked release. `SBCL` names the SBCL (default
`sbcl`). `SOURCE-DIRECTORY` is where the release will be installed: every
definition names its file there, for `M-.` in SLY. The generated bindings are
named under `vendor/cl-wayland-client/generated/`, which the release does not
hold. A failed build leaves no `OUTPUT`. ASDF's record of the bundled systems
still names the build directory, which nothing reads.

The build ends with `check-image`, which starts the executable with `--version`
and expects the line `orrery VERSION`.

**Never strip the executable.** The saved Lisp heap is appended to the SBCL
runtime, and stripping removes it. What is left can be a bare Lisp prompt that
reports success. A package must turn stripping off.

The probes in `t/packaging/test_image.py` build an image of their own. These
point them at an installed one:

| Variable | What |
|---|---|
| `ORRERY_IMAGE` | the executable to probe |
| `ORRERY_SESSION` | the installed `orrery-session`, for `test_installed_session.py` (below) |
| `ORRERY_IMAGE_SOURCES` | the source directory it was built to name (default `/usr/share/orrery/src/`) |
| `ORRERY_CLI` | the CLI (default: `orrery` on `PATH` with `ORRERY_IMAGE`, else the release's `bin/orrery`) |
| `ORRERY_TEST_SLY` | SLY's directory, which holds `slynk/slynk.asd`; required, and set by the development shell |
| `ORRERY_IMAGE_WRAPPED` | the program that `ORRERY_IMAGE`, a wrapper, starts; it holds the saved heap |
| `ORRERY_IMAGE_MODULES` | set when the package can load SBCL's other modules, as the Nix one can |
| `ORRERY_SANDBOX_PROC` | `bind` gives the probes' sandbox the `/proc` they run under, where a new one cannot be mounted |

`t/packaging/test_packages.py` also tests the wrappers of the package at
`ORRERY_PACKAGE`, its prefix. It is skipped without one.

Besides the packages' own dependencies (river, foot, jq, socat, coreutils,
Python 3) the probes need `bwrap` (bubblewrap), a SLY source tree, and for the
stripped-image probe `strip` (binutils).

## The suites

    just integration [stock]
    just external EXECUTABLE [IMAGE [stock]]

`integration` is the source run; `stock` puts nixpkgs' unpatched river first on
`PATH`. `external` runs only the tests that launch orrery, with EXECUTABLE, an
absolute path, in place of `scripts/session`, and fails a session that does not
run IMAGE: the program a wrapper starts, the executable itself by default (`""`
keeps that default). A test that river lacks a protocol for is skipped, and the
report names it.

From an unpacked release, without `just`:

    ORRERY_RUN=PROGRAM scripts/release-suite orrery/integration
    ORRERY_EXECUTABLE=... scripts/release-suite orrery/external

Both need, on `PATH`, plain SBCL as `sbcl`, the river to be tested, foot, wtype,
fd, jq, socat and coreutils; FiveAM where ASDF finds it, which a release does
not hold (Arch's `cl-fiveam`, or its sources in `~/common-lisp/`); a font; `XDG_RUNTIME_DIR`, a directory of the user's
own; and:

| Variable | What |
|---|---|
| `WAYLAND_PROTOCOL_DIRS` | the protocols that only the tests use, of wayland-protocols and wlr-protocols (default: theirs under `/usr/share`) |
| `ORRERY_RUN` | for the source run, a program that runs its arguments with jq and socat on `PATH`, whatever `PATH` it is given: a script of `PATH=/usr/bin; export PATH; exec "$@"` |
| `ORRERY_EXECUTABLE`, `ORRERY_EXECUTABLE_IMAGE` | for the external run, EXECUTABLE and IMAGE as above |
| `XDG_CACHE_HOME` | one for each release: all its files have one time, and ASDF would take an earlier release's fasls for current ones |

## Changing a pin

Edit the library's `version`, `url` and `sha256` in `libraries.toml`; take the
files nixpkgs pins. Read the new licence text and update `licence`. Then run
`just package-test`, which builds the release offline. A patch goes in this
directory and is named in the library's `patches`.

## The installer

    packaging/install PREFIX [STAGING]
    just compare-packages FIRST SECOND

Run `install` from an unpacked release. It builds the executable and writes to
`STAGING` followed by `PREFIX`, from where the files are to be run. `SBCL` is as
for `build-image`. Directories and programs have mode 755, other files 644.

| Below `PREFIX` | What |
|---|---|
| `bin/` | `orrery-wm`, `orrery-session`, `orrery`, `orrery-project-files` |
| `share/wayland-sessions/orrery.desktop` | the session entry, which runs `PREFIX/bin/orrery-session` |
| `share/orrery/src/` | the Lisp sources, which the executable's definitions name |
| `share/orrery/examples/` | a starter `init.lisp` and `ready` hook |
| `share/orrery/noctalia/` | the noctalia plugins, without their tests |
| `share/doc/orrery/` | the README and `docs/` |
| `share/licenses/orrery/` | every licence text |

A package adds what it must (dependencies, wrappers, no stripping) and installs
no file of its own. `compare-packages` takes two installed prefixes, names each
file that only one holds, and fails too unless each session entry runs the
launcher of its own package. The exceptions, the originals that Nix's wrappers
keep, are listed by path in `compare_packages.py`.

## The Arch package

`PKGBUILD` builds beside `orrery-VERSION.tar`, the release archive (README,
"Arch Linux"), and prints its digest. Its `pkgver` is `orrery.asd`'s version,
which a test holds it to.

With docker, in the development shell:

    packaging/arch/containers build ARCHIVE OUTPUT
    packaging/arch/containers probe PACKAGE ARCHIVE OUTPUT
    packaging/arch/containers session PACKAGE ARCHIVE OUTPUT
    packaging/arch/containers suites PACKAGE ARCHIVE OUTPUT

`build` runs the archive's `PKGBUILD` as an ordinary user with no network, then
`namcap`. `probe` and `session` install the package where there is no SBCL and run
the archive's `test_image.py` and `test_installed_session.py`. `suites` has SBCL: it
runs the integration suite from the archive, then installs the package and runs
the external one with it. Packages and logs go to `OUTPUT`. The images are
`orrery-sl057-build`, `orrery-sl057-clean` and `orrery-sl057-suites`.

Docker masks parts of `/proc`, so the probes' `bwrap` cannot mount one of its
own there. `probe` and `session` set `ORRERY_SANDBOX_PROC=bind`; the clean container
holds nothing of the build for it to show.

### A login in a virtual machine

    scripts/arch-guest make PACKAGE
    scripts/arch-guest start [again]
    scripts/arch-guest ssh [COMMAND...]

`make` downloads Arch's image, if it has none, and runs `scripts/setup-arch-guest` in a
machine made from it: that installs a login screen, the package and the portals, and makes
an account with an empty home, `orrery`, password `orrery`. `start` opens the machine in a
window as `make` left it, for a login by hand; `start again` opens it as you left it. `ssh`
is for a look inside. It needs QEMU with KVM, which the development shell does not have.

If your own window manager takes the keys, let them through first: in orrery,
Super+Shift+Escape (`docs/keys.md`).

In another virtual machine, run `setup-arch-guest PACKAGE` as root. Its header says which
image and graphics it was written for.

## The Nix package

    nix build .#orrery

`flake.nix` makes the release archive (`passthru.archive`; the build prints its
digest) and runs `install` with the store path as `PREFIX`. It adds the
wrappers: the C libraries, river, the tools each program runs, and SBCL's
modules. Each variable it changes for `orrery-wm` or `orrery-session` is saved,
so that clients get the user's value. Nothing is stripped.

To probe a built package, in the development shell, give the variables above and
unset `LD_LIBRARY_PATH`, so that only the wrappers can find the libraries:

    P=$(nix build .#orrery --no-link --print-out-paths)
    env -u LD_LIBRARY_PATH ORRERY_PACKAGE=$P ORRERY_IMAGE=$P/bin/orrery-wm \
      ORRERY_IMAGE_WRAPPED=$P/bin/.orrery-wm-wrapped ORRERY_IMAGE_MODULES=1 \
      ORRERY_IMAGE_SOURCES=$P/share/orrery/src/ ORRERY_CLI=$P/bin/orrery \
      python3 -B -m unittest discover -s t/packaging -p test_image.py

Then run it again with `-p test_packages.py -k Wrapped`.

## The installed session

`t/packaging/test_installed_session.py` runs the supervisor's faults with an
installed launcher and executable, a headless river and the shipped timings, and
has the executable name a wheel binding that stock river cannot take. It takes
minutes. Without `ORRERY_SESSION` it is skipped, but for the check of the names.
With it, `ORRERY_IMAGE` (the `orrery-wm` beside the launcher) and `ORRERY_CLI`
must be given too, and `ORRERY_STOCK_RIVER` is the prefix of a stock river (the
development shell sets nixpkgs'). The other variables are those above. In the
development shell, for the Nix package, with `P` as above:

    env -u LD_LIBRARY_PATH ORRERY_SESSION=$P/bin/orrery-session \
      ORRERY_IMAGE=$P/bin/orrery-wm ORRERY_CLI=$P/bin/orrery \
      python3 -B -m unittest discover -v -s t/packaging -p test_installed_session.py

## The session supervisor

    orrery-session [--manager PROGRAM]

`PROGRAM` is `orrery-wm` beside `orrery-session` unless given. It gets no
arguments.

The outer mode, which a login runs, starts `river` once and ends it when the
session cannot go on. River runs the supervisor mode (`--supervise SOCKET`) as
its init. That mode publishes the session, runs `PROGRAM`, starts it again
while River lives, and runs the ready hook each time `PROGRAM` is managing.

A restart is immediate and free after exit status 0 when `PROGRAM` had said
both that it was managing and that startup was complete. Every other end is a
failure. A start that is not managing within 30 s is stopped. Retries follow
after 1 s, then 5 s. The session ends at the third failure within 30 s, or the
third start in a row that never managed.

Environment read:

| Variable | Use |
|---|---|
| `PATH` | finds `river`, `dbus-update-activation-environment` and `systemctl` |
| `XDG_RUNTIME_DIR` | required: the private socket, and the default control socket |
| `XDG_CONFIG_HOME` | the hook, `orrery/ready` (default `~/.config`) |
| `XDG_STATE_HOME` | the log, `orrery/session.log` (default `~/.local/state`) |
| `ORRERY_SOCKET` | kept if not empty, else `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock` |
| `ORRERY_HAD_*`, `ORRERY_OLD_*` | saved variables, restored for the hook only |

River is started with `XDG_CURRENT_DESKTOP=orrery:river` and
`XDG_SESSION_TYPE=wayland`. Those two, `WAYLAND_DISPLAY`, `DISPLAY` when set
and `ORRERY_SOCKET` are published to D-Bus activation and, if there is one, the
systemd user manager. At the end they are cleared, unless the user manager
names another display.

Files: the hook (optional, executable) and the log, which also has the output
of River, `PROGRAM` and the hook. The supervisor does not touch control
sockets.

Exit status: 0 when River exited 0 and nothing went wrong; 2 after too many
failures, when the supervisor never answered, when River failed or could not
start, after an unexpected error, and without `XDG_RUNTIME_DIR`. Never 1: SDDM takes that for
a failed login, and leaves a black screen in place of its greeter.

Limits:

- One graphical session per account.
- A child gets 2 s after TERM, then KILL, and 2 s more. If it still cannot be
  reaped the session is abandoned.
- `orrery-session` can return before the supervisor has finished clearing. With
  a child that ignores TERM the clearing can come some seconds after the return,
  so a login made at once could have its values emptied.
