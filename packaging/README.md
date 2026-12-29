# Packaging

| File | What it is |
|---|---|
| `archive.py` | writes the release archive |
| `libraries.toml` | the pinned Lisp libraries; its header describes the fields |
| `licences/` | texts for the libraries that ship none |
| `release.lisp` | the ASDF registry of an unpacked release |
| `build-image` | builds the executable from an unpacked release |
| `build-image.lisp` | the build's steps, up to the save |
| `image.lisp` | what the executable does at each start |
| `check-image` | fails an executable that does not start as Orrery |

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
| `ORRERY_IMAGE_SOURCES` | the source directory it was built to name (default `/usr/share/orrery/src/`) |
| `ORRERY_CLI` | the CLI (default: `orrery` on `PATH` with `ORRERY_IMAGE`, else the release's `bin/orrery`) |
| `ORRERY_TEST_SLY` | SLY's directory, which holds `slynk/slynk.asd`; required, and set by the development shell |

Besides the packages' own dependencies (river, foot, jq, socat, coreutils,
Python 3) the probes need `bwrap` (bubblewrap), a SLY source tree, and for the
stripped-image probe `strip` (binutils).

## Changing a pin

Edit the library's `version`, `url` and `sha256` in `libraries.toml`; take the
files nixpkgs pins. Read the new licence text and update `licence`. Then run
`just package-test`, which builds the release offline. A patch goes in this
directory and is named in the library's `patches`.
