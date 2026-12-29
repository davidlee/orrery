"""What a package installs (SL-057): packaging/install, and the comparison of
two installed prefixes."""

import json
import os
import re
import runpy
import shutil
import stat
import subprocess
import sys
import threading
import unittest
from pathlib import Path
from typing import Any

from support import (
  HEADLESS,
  REPOSITORY,
  Installation,
  RiverSession,
  Sandbox,
  eventually,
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


class Recipe(unittest.TestCase):
  def test_the_arch_package_has_the_version_of_the_system(self) -> None:
    program = runpy.run_path(str(REPOSITORY / "packaging" / "archive.py"))
    pkgbuild = (REPOSITORY / "packaging" / "PKGBUILD").read_text()
    stated = re.findall(r"^pkgver=(.*)$", pkgbuild, re.MULTILINE)
    self.assertEqual(stated, [program["version"](REPOSITORY)])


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


# The prefix of a package whose programs are wrapped, the Nix one.
PACKAGE = os.environ.get("ORRERY_PACKAGE")

# A client that writes the environment it is given, and then says it has.
ENVIRONMENT_INIT = """
(orrery:spawn (list "sh" "-c" "cd && env -0 >env.tmp && mv env.tmp env"))
"""


@unittest.skipUnless(PACKAGE, "ORRERY_PACKAGE is not set: a wrapped package's prefix")
class Wrapped(unittest.TestCase):
  """A wrapped package's programs, none of whose tools the user has on PATH."""

  prefix: Path
  installed: Installation
  sandbox: Sandbox
  session: RiverSession

  @classmethod
  def setUpClass(cls) -> None:
    assert PACKAGE
    cls.prefix = Path(PACKAGE).resolve()
    sources = f"{cls.prefix}/share/orrery/src/"
    cls.installed = Installation(
      cls.prefix / "bin" / "orrery-wm", sources, cls.prefix / "bin" / "orrery"
    )
    # river starts the session here, and the client that reports its
    # environment needs the rest; the package brings everything it runs itself.
    cls.sandbox = Sandbox(cls, cls.installed, "river", "sh", "env", "mv")
    cls.session = RiverSession(cls, cls.sandbox, ENVIRONMENT_INIT)
    (cls.sandbox.work / "empty").mkdir()

  def bare(self, *command: str | Path, **variables: str) -> str:
    """What COMMAND, run with nothing on PATH, says; it must succeed."""
    empty = {"PATH": str(self.sandbox.work / "empty")}
    result = self.sandbox.run(*command, variables=self.session.socket | empty | variables)
    self.assertEqual(result.returncode, 0, f"{result.stderr}\n{self.session.log()}")
    return result.stdout

  def assert_users_environment(self, sandbox: Sandbox, library_path: str | None) -> None:
    """The client that ENVIRONMENT_INIT spawned in SANDBOX has the PATH and
    LIBRARY_PATH the session was started with, and nothing of orrery's."""
    written = sandbox.home / "env"
    eventually(written.is_file, "environment from the client")
    client = dict(entry.split("=", 1) for entry in written.read_text().split("\0") if entry)
    self.assertEqual(client["PATH"], str(sandbox.bin))
    self.assertEqual(client.get("LD_LIBRARY_PATH"), library_path)
    private = [name for name in client if name.startswith(("ORRERY_HAD_", "ORRERY_OLD_"))]
    self.assertEqual(private, [])
    self.assertNotIn("SBCL_HOME", client)

  def terminal(self) -> dict[str, Any]:
    """A terminal's window, spawned by the CLI unless there is one."""

    def windows() -> list[dict[str, Any]]:
      listed = json.loads(self.bare(self.installed.cli, "--json", "windows"))
      return [window for window in listed if window["app_id"] == "foot"]

    if not windows():
      self.bare(self.installed.cli, "spawn-terminal")
    return eventually(windows, "foot window")[0]

  def test_a_client_gets_the_users_environment(self) -> None:
    # A development shell has a library path, which the session is then given.
    self.assert_users_environment(self.sandbox, os.environ.get("LD_LIBRARY_PATH"))

  def test_the_cli_opens_a_terminal(self) -> None:
    self.assertEqual(self.terminal()["app_id"], "foot")

  def test_project_files_are_listed(self) -> None:
    root = write(self.sandbox.home / "project", {"notes.txt": ""})
    listed = self.bare(self.prefix / "bin" / "orrery-project-files", root)
    self.assertEqual([row["title"] for row in json.loads(listed)], ["notes.txt"])

  def test_the_preview_captures_a_window(self) -> None:
    identifier = self.terminal()["identifier"]
    shot = self.sandbox.work / "shot.png"
    [display] = [
      path.name for path in self.sandbox.runtime.glob("wayland-*") if path.suffix != ".lock"
    ]
    preview = self.prefix / "share" / "orrery" / "noctalia" / "picker" / "preview"
    self.bare(preview, "window", identifier, "0", "0", shot, WAYLAND_DISPLAY=display)
    self.assertEqual(shot.read_bytes()[:8], b"\x89PNG\r\n\x1a\n")

  def test_follow_prints_the_keymap_events(self) -> None:
    follow = self.prefix / "share" / "orrery" / "noctalia" / "keys" / "follow"
    empty = {"PATH": str(self.sandbox.work / "empty")}
    process = subprocess.Popen(
      self.sandbox.command(follow, variables=self.session.socket | empty),
      stdin=subprocess.DEVNULL,
      stdout=subprocess.PIPE,
      text=True,
    )
    self.addCleanup(process.communicate)
    self.addCleanup(process.kill)
    # One that never speaks is killed, which ends its output.
    watchdog = threading.Timer(30, process.kill)
    watchdog.start()
    self.addCleanup(watchdog.cancel)
    assert process.stdout
    said = next((line for line in process.stdout if line.strip()), "{}")
    snapshot = json.loads(said)
    self.assertEqual((snapshot.get("event"), "keymap" in snapshot), ("snapshot", True), said)

  def test_a_login_gives_clients_the_users_environment(self) -> None:
    sandbox = Sandbox(self, self.installed, "sh", "env", "mv")
    # The real ones would tell the user's own session.
    for name in ("dbus-update-activation-environment", "systemctl"):
      stand_in = sandbox.bin / name
      stand_in.write_text("#!/bin/sh\n")
      stand_in.chmod(0o755)
    write(sandbox.home, {".config/orrery/init.lisp": ENVIRONMENT_INIT})
    # As a login leaves them; a development shell, which this may run in, does not.
    login = ("/bin/sh", "-c", 'unset LD_LIBRARY_PATH; exec "$0"')
    session = subprocess.Popen(
      sandbox.command(*login, self.prefix / "bin" / "orrery-session", variables=HEADLESS),
      stdin=subprocess.DEVNULL,
    )
    self.addCleanup(session.wait)
    self.addCleanup(session.kill)
    log = sandbox.home / ".local" / "state" / "orrery" / "session.log"

    def said() -> str:
      return log.read_text(errors="replace") if log.exists() else ""

    try:
      eventually(lambda: "orrery: startup-complete" in said(), "start", timeout=120)
      self.assert_users_environment(sandbox, None)
    except AssertionError as missing:
      raise AssertionError(f"{missing}\n{said()}") from None
