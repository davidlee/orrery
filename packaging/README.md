# Packaging

| File | What it is |
|---|---|
| `archive.py` | writes the release archive |
| `libraries.toml` | the pinned Lisp libraries; its header describes the fields |
| `licences/` | texts for the libraries that ship none |
| `release.lisp` | the ASDF registry of an unpacked release |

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

## Changing a pin

Edit the library's `version`, `url` and `sha256` in `libraries.toml`; take the
files nixpkgs pins. Read the new licence text and update `licence`. Then run
`just package-test`, which builds the release offline. A patch goes in this
directory and is named in the library's `patches`.
