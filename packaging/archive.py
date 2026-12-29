#!/usr/bin/env python3
"""Prepare the release archive: orrery, its pinned Lisp libraries and every
licence text, the same bytes each time (SL-057)."""

import argparse
import hashlib
import http.client
import io
import os
import re
import stat
import subprocess
import sys
import tarfile
import tempfile
import textwrap
import tomllib
import urllib.request
from collections.abc import Iterable, Iterator
from contextlib import contextmanager, nullcontext
from dataclasses import dataclass
from pathlib import Path
from xml.etree import ElementTree

# What a release takes from the tree.
CONTENTS = (
  # the build
  *("orrery.asd", "src", "projects", "vendor", "protocols"),
  # what is installed
  *("bin", "contrib", "docs", "README.md", "orrery.jpg", "orrery-logo.svg"),
  *("LICENCE-GPLv3.txt", "packaging"),
  # the suites
  *("scripts", "t"),
)
MTIME = 315532800  # 1980-01-01
TIMEOUT = 60  # seconds, for each step of a fetch
FAILURES = (
  OSError,
  ValueError,
  KeyError,
  tarfile.TarError,
  ElementTree.ParseError,
  http.client.HTTPException,
)


class ReleaseError(Exception):
  """What stops a release, in one line."""


@contextmanager
def naming(component: str) -> Iterator[None]:
  """Report any failure as COMPONENT's."""
  try:
    yield
  except (ReleaseError, *FAILURES) as error:
    raise ReleaseError(f"{component}: {error}") from error


@dataclass(frozen=True)
class Library:
  name: str
  url: str
  sha256: str
  licence_file: str | None
  patches: tuple[str, ...]


@dataclass(frozen=True)
class Member:
  """A file of the archive, NAME below its top directory."""

  name: str
  content: bytes
  executable: bool = False


def read_pins(tree: Path) -> list[Library]:
  pins = tomllib.loads((tree / "packaging" / "libraries.toml").read_text())
  libraries = []
  for name, pin in pins.items():
    with naming(name):
      patches = tuple(pin.get("patches", ()))
      libraries.append(Library(name, pin["url"], pin["sha256"], pin.get("licence-file"), patches))
  return libraries


def cache_directory() -> Path:
  cache = os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache"
  return Path(cache) / "orrery" / "libraries"


def write_atomically(file: Path, content: bytes) -> None:
  file.parent.mkdir(parents=True, exist_ok=True)
  with tempfile.NamedTemporaryFile(dir=file.parent, delete_on_close=False) as temporary:
    temporary.write(content)
    temporary.close()
    os.chmod(temporary.name, 0o644)
    os.replace(temporary.name, file)


def verified(content: bytes, library: Library) -> bytes:
  found = hashlib.sha256(content).hexdigest()
  if found != library.sha256:
    raise ReleaseError(f"SHA-256 is {found}, pinned {library.sha256}")
  return content


def library_bytes(library: Library, directory: Path | None) -> bytes:
  """The verified bytes of LIBRARY: from DIRECTORY, which is never added to, or
  else from the cache, fetched into it first."""
  file = (directory or cache_directory()) / library.url.rsplit("/", 1)[-1]
  if directory or file.exists():
    return verified(file.read_bytes(), library)
  with urllib.request.urlopen(library.url, timeout=TIMEOUT) as response:
    content = verified(response.read(), library)
  write_atomically(file, content)
  return content


def unpack(content: bytes, into: Path) -> Path:
  """Unpack a library's tarball into INTO and answer its one top directory."""
  with tarfile.open(fileobj=io.BytesIO(content)) as archive:
    archive.extractall(into, filter="data")
  [top] = into.iterdir()
  return top


def apply_patch(directory: Path, patch: Path) -> None:
  command = ["patch", "--batch", "--forward", "--fuzz=0", "--no-backup-if-mismatch"]
  result = subprocess.run(
    [*command, "-p1", "-i", str(patch.resolve())],
    cwd=directory,
    check=False,
    capture_output=True,
    text=True,
  )
  if result.returncode:
    said = " ".join((result.stdout + result.stderr).split())
    raise ReleaseError(f"{patch.name} does not apply: {said}")


def members_under(source: Path, name: str) -> Iterator[Member]:
  """The files at or below SOURCE, as NAME in the archive."""
  mode = source.lstat().st_mode
  if stat.S_ISDIR(mode):
    for child in source.iterdir():
      yield from members_under(child, f"{name}/{child.name}")
  elif stat.S_ISREG(mode):
    yield Member(name, source.read_bytes(), bool(mode & stat.S_IXUSR))
  else:
    raise ReleaseError(f"{name} is neither a file nor a directory")


def licence_member(directory: str, file: str, text: bytes) -> Member:
  if not text.strip():
    raise ReleaseError(f"empty licence text in {file}")
  return Member(f"licences/{directory}/{file}", text)


def licence(component: str, file: Path) -> Member:
  if not file.is_file():
    raise ReleaseError(f"no licence text at {file.name}")
  return licence_member(component, file.name, file.read_bytes())


def vendored_licences(system: Path) -> Iterator[Member]:
  files = [f for f in system.iterdir() if f.name.startswith(("LICENCE", "LICENSE", "COPYING"))]
  if not files:
    raise ReleaseError("no licence text")
  return (licence(system.name, file) for file in files)


def protocol_licence(xml: Path) -> Member:
  notice = ElementTree.parse(xml).getroot().findtext("copyright", "")
  text = textwrap.dedent(notice).strip("\n")
  return licence_member("protocols", f"{xml.stem}.txt", f"{text}\n".encode())


def licences(tree: Path) -> Iterator[Member]:
  """The texts of what the tree itself holds; a library's come with it."""
  with naming("orrery"):
    yield licence("orrery", tree / "LICENCE-GPLv3.txt")
  for system in (path for path in (tree / "vendor").iterdir() if path.is_dir()):
    with naming(system.name):
      yield from vendored_licences(system)
  for xml in (tree / "protocols").rglob("*.xml"):
    with naming(xml.stem):
      yield protocol_licence(xml)


def library_members(library: Library, tree: Path, directory: Path | None) -> Iterator[Member]:
  """The patched sources of LIBRARY and its licence text."""
  packaging = tree / "packaging"
  with naming(library.name), tempfile.TemporaryDirectory() as temporary:
    top = unpack(library_bytes(library, directory), Path(temporary))
    for patch in library.patches:
      apply_patch(top, packaging / patch)
    own = library.licence_file
    text = top / own if own else packaging / "licences" / f"{library.name}.txt"
    yield licence(library.name, text)
    yield from members_under(top, f"lib/{library.name}")


def release_members(tree: Path, directory: Path | None) -> Iterator[Member]:
  for name in CONTENTS:
    yield from members_under(tree / name, name)
  for library in read_pins(tree):
    yield from library_members(library, tree, directory)
  yield from licences(tree)


def version(tree: Path) -> str:
  """The :version of system orrery, the only place it is stated."""
  stated = re.search(
    r'\(defsystem\s+"orrery"(?:(?!\(defsystem).)*?:version\s+"([^"]+)"',
    (tree / "orrery.asd").read_text(),
    re.DOTALL,
  )
  if not stated:
    raise ReleaseError("orrery.asd: system orrery states no :version")
  return stated[1]


def tar_bytes(members: Iterable[Member], top: str) -> bytes:
  """An uncompressed tar of MEMBERS below TOP, holding nothing but their names,
  contents and execute bits."""
  buffer = io.BytesIO()
  with tarfile.open(fileobj=buffer, mode="w", format=tarfile.PAX_FORMAT) as archive:
    for member in sorted(members, key=lambda member: member.name):
      info = tarfile.TarInfo(f"{top}/{member.name}")
      info.size = len(member.content)
      info.mtime = MTIME
      info.mode = 0o755 if member.executable else 0o644
      archive.addfile(info, io.BytesIO(member.content))
  return buffer.getvalue()


@contextmanager
def committed_tree(revision: str) -> Iterator[Path]:
  """The tree of REVISION in this program's repository, unpacked."""
  result = subprocess.run(
    ["git", "archive", "--format=tar", revision, "--", *CONTENTS],
    cwd=Path(__file__).resolve().parents[1],
    check=False,
    capture_output=True,
  )
  if result.returncode:
    said = " ".join(result.stderr.decode(errors="replace").split())
    raise ReleaseError(f"revision {revision}: {said}")
  with tempfile.TemporaryDirectory() as temporary:
    with tarfile.open(fileobj=io.BytesIO(result.stdout)) as archive:
      archive.extractall(temporary, filter="data")
    yield Path(temporary)


def arguments() -> argparse.Namespace:
  parser = argparse.ArgumentParser(description=__doc__)
  parser.add_argument("output", type=Path, help="the archive to write")
  source = parser.add_mutually_exclusive_group()
  source.add_argument("--revision", default="HEAD", help="a committed tree (default: HEAD)")
  source.add_argument("--tree", type=Path, help="a plain source tree instead")
  parser.add_argument("--libraries", type=Path, help="the library files; nothing is fetched")
  return parser.parse_args()


def main() -> int:
  options = arguments()
  source = nullcontext(options.tree) if options.tree else committed_tree(options.revision)
  try:
    with source as tree:
      members = release_members(tree, options.libraries)
      content = tar_bytes(members, f"orrery-{version(tree)}")
      write_atomically(options.output, content)
  except (ReleaseError, *FAILURES) as error:
    print(error, file=sys.stderr)
    return 1
  print(f"{hashlib.sha256(content).hexdigest()}  {options.output}")
  return 0


if __name__ == "__main__":
  sys.exit(main())
