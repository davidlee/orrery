"""What a package installs (SL-057): packaging/install, and the comparison of
two installed prefixes."""

import shutil
import stat
import sys
import unittest
from pathlib import Path

from support import (
  REPOSITORY,
  needs_a_build,
  run,
  succeeded,
  temporary_directory,
  unpacked_release,
  write,
)

INSTALL = REPOSITORY / "packaging" / "install"
COMPARE = REPOSITORY / "packaging" / "compare_packages.py"
ENTRY = "share/wayland-sessions/orrery.desktop"
LAUNCHER = "bin/orrery-session"


def tree(test: unittest.TestCase, prefix: str, *extra: str, entry: str = "") -> Path:
  """A made-up installed prefix, whose session entry runs PREFIX's launcher
  unless ENTRY says what it holds, with each of EXTRA besides."""
  files = {name: "" for name in (LAUNCHER, "bin/orrery", *extra)}
  files[ENTRY] = entry or f"[Desktop Entry]\nExec={prefix}/{LAUNCHER}\n"
  return write(temporary_directory(test), files)


def compare(first: Path, second: Path) -> tuple[int, str]:
  result = run(sys.executable, "-B", COMPARE, first, second)
  return result.returncode, result.stdout


class Comparison(unittest.TestCase):
  def test_a_file_in_one_package_is_named(self) -> None:
    arch = tree(self, "/usr")
    # Nix's wrappers keep the program they wrap beside them.
    nix = tree(self, "/nix/store/x", "bin/.orrery-wrapped")
    self.assertEqual(compare(arch, nix), (0, ""))
    write(arch, {"share/doc/orrery/extra.md": ""})
    write(nix, {"bin/.other-wrapped": ""})
    status, said = compare(arch, nix)
    self.assertEqual(status, 1)
    self.assertEqual(
      said.splitlines(),
      [f"only in {arch}: share/doc/orrery/extra.md", f"only in {nix}: bin/.other-wrapped"],
    )

  def test_the_session_entry_runs_its_own_launcher(self) -> None:
    good = tree(self, "/usr")
    bad = {
      "another program": tree(self, "/usr", entry="Exec=/usr/bin/orrery\n"),
      "not absolute": tree(self, "/usr", entry="Exec=orrery-session\n"),
      "no Exec": tree(self, "/usr", entry="Name=Orrery\n"),
      "no entry": tree(self, "/usr"),
      "no launcher": tree(self, "/usr"),
    }
    (bad["no entry"] / ENTRY).unlink()
    (bad["no launcher"] / LAUNCHER).unlink()
    for case, broken in bad.items():
      for first, second in ((good, broken), (broken, good)):
        with self.subTest(case, broken_is_first=first == broken):
          status, said = compare(first, second)
          self.assertEqual(status, 1)
          self.assertIn(f"{broken}: {ENTRY}", said)


class Installer(unittest.TestCase):
  def test_a_prefix_that_is_not_absolute_is_refused(self) -> None:
    staging = temporary_directory(self)
    for arguments in ((), ("usr", staging), ("/usr", staging, "more")):
      with self.subTest(arguments):
        self.assertEqual(run(INSTALL, *arguments).returncode, 2)
    self.assertEqual(list(staging.iterdir()), [])


# Below the prefix: what is there at the least, and which of it are programs.
PROGRAMS = (
  "bin/orrery-wm",
  "bin/orrery-session",
  "bin/orrery",
  "bin/orrery-project-files",
  "share/orrery/examples/ready",
  "share/orrery/noctalia/picker/preview",
  "share/orrery/noctalia/keys/follow",
)
DATA = (
  ENTRY,
  "share/orrery/src/orrery.asd",
  "share/orrery/src/packaging/image.lisp",
  "share/orrery/src/src/model/geometry.lisp",
  "share/orrery/src/projects/reload.lisp",
  "share/orrery/src/vendor/cl-wayland-client/core.lisp",
  "share/orrery/src/lib/jzon/src/jzon.lisp",
  "share/orrery/examples/init.lisp",
  "share/orrery/noctalia/README.md",
  "share/orrery/noctalia/picker/plugin.toml",
  "share/orrery/noctalia/keys/plugin.toml",
  "share/doc/orrery/README.md",
  "share/doc/orrery/orrery.jpg",
  "share/doc/orrery/orrery-logo.svg",
  "share/doc/orrery/docs/session.md",
  "share/licenses/orrery/orrery/LICENCE-GPLv3.txt",
)
NEVER = (
  "bin/orrery-project-for",
  "share/orrery/noctalia/check.luau",
  "share/orrery/noctalia/*/test/*",
  "share/doc/orrery/docs/GLIVER-VS-ARGEN.md",
)


@needs_a_build
class Installed(unittest.TestCase):
  """This checkout's release, installed with prefix /usr below a staging root."""

  root: Path  # of the build, temporary and staging directories
  prefix: Path
  files: dict[str, Path]

  @classmethod
  def setUpClass(cls) -> None:
    cls.root = temporary_directory(cls).resolve()
    build, staging = cls.root / "build", cls.root / "staging"
    build.mkdir()
    install = unpacked_release(build) / "packaging" / "install"
    (build / "tmp").mkdir()
    sbcl = shutil.which("sbcl-bare")
    assert sbcl, "sbcl-bare is not on PATH: run this in the development shell"
    # The umask shows that the installed modes do not depend on it.
    umasked = ("sh", "-c", 'umask 077; exec "$@"', "sh")
    builder = {"SBCL": sbcl, "HOME": str(build), "TMPDIR": str(build / "tmp")}
    succeeded(run(*umasked, install, "/usr", staging, **builder))
    cls.prefix = staging / "usr"
    cls.files = {
      path.relative_to(cls.prefix).as_posix(): path
      for path in cls.prefix.rglob("*")
      if not path.is_dir()
    }

  def test_no_staging_path_is_installed(self) -> None:
    # The executable holds ASDF's record of the build directory, which is
    # accepted.
    made_in = bytes(self.root)
    holding = [
      name
      for name, path in self.files.items()
      if name != "bin/orrery-wm" and made_in in path.read_bytes()
    ]
    self.assertEqual(holding, [])
    entry = self.files[ENTRY].read_text().splitlines()
    self.assertIn("DesktopNames=orrery;river;", entry)
    self.assertIn(f"Exec=/usr/{LAUNCHER}", entry)

  def test_the_listed_files_are_installed_with_their_modes(self) -> None:
    self.assertEqual(sorted({*PROGRAMS, *DATA} - self.files.keys()), [])
    unwanted = [n for n in self.files if any(Path(n).full_match(pattern) for pattern in NEVER)]
    self.assertEqual(unwanted, [])
    modes = {name: stat.S_IMODE(path.lstat().st_mode) for name, path in self.files.items()}
    expected = {name: 0o755 if name in PROGRAMS else 0o644 for name in self.files}
    self.assertEqual(modes, expected)
    directories = [path for path in (self.prefix, *self.prefix.rglob("*")) if path.is_dir()]
    self.assertEqual({stat.S_IMODE(path.stat().st_mode) for path in directories}, {0o755})
    source = "share/orrery/src/"
    others = [
      n for n in self.files if n.startswith(source) and Path(n).suffix not in (".lisp", ".asd")
    ]
    self.assertEqual(others, [])
    # The build left nothing behind.
    self.assertEqual(list((self.root / "build" / "tmp").iterdir()), [])
