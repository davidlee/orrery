"""What the packaging tests share (SL-057)."""

import atexit
import contextlib
import functools
import json
import os
import shutil
import signal
import subprocess
import sys
import tarfile
import tempfile
import threading
import time
import unittest
from collections.abc import Callable, Mapping
from dataclasses import dataclass, replace
from pathlib import Path
from typing import Any

REPOSITORY = Path(__file__).resolve().parents[2]
# Where a release is installed, unless ORRERY_IMAGE_SOURCES says otherwise.
SOURCES = "/usr/share/orrery/src/"

# On a test that builds a release: it needs the real libraries and SBCL.
needs_a_build = unittest.skipIf(
  os.environ.get("PACKAGING_TESTS") == "quick", "PACKAGING_TESTS=quick"
)

Test = type[unittest.TestCase] | unittest.TestCase


def at_end_of(test: Test, cleanup: Callable[[], object]) -> None:
  """Call CLEANUP when TEST, a test or a whole class, has ended."""
  if isinstance(test, type):
    test.addClassCleanup(cleanup)
  else:
    test.addCleanup(cleanup)


def temporary_directory(test: Test) -> Path:
  """A directory that lasts as long as TEST."""
  temporary = tempfile.TemporaryDirectory()
  at_end_of(test, temporary.cleanup)
  return Path(temporary.name)


def run(*command: str | Path, **variables: str) -> subprocess.CompletedProcess[str]:
  """Run COMMAND with VARIABLES added to the environment, and no inherited GIT_*."""
  environment = {name: value for name, value in os.environ.items() if not name.startswith("GIT_")}
  return subprocess.run(
    [str(part) for part in command],
    check=False,
    env=environment | variables,
    capture_output=True,
    text=True,
  )


def succeeded(result: subprocess.CompletedProcess[str]) -> None:
  """Raise, with the end of what it said, unless RESULT is a success."""
  if result.returncode:
    raise RuntimeError(f"{result.args}:\n{result.stdout[-4000:]}{result.stderr[-4000:]}")


def write(root: Path, files: dict[str, str]) -> Path:
  """Write each of FILES, a path below ROOT and its text, and answer ROOT."""
  for name, content in files.items():
    (root / name).parent.mkdir(parents=True, exist_ok=True)
    (root / name).write_text(content)
  return root


def script(path: Path, text: str) -> Path:
  """Make PATH a program that holds TEXT."""
  path.parent.mkdir(parents=True, exist_ok=True)
  path.write_text(text)
  path.chmod(0o755)
  return path


def eventually[T](probe: Callable[[], T], what: str, timeout: float = 30) -> T:
  """PROBE's first true answer, asked again until there is one or TIMEOUT."""
  deadline = time.monotonic() + timeout
  while not (answer := probe()):
    if time.monotonic() > deadline:
      raise AssertionError(f"no {what} within {timeout} s")
    time.sleep(0.05)
  return answer


def unpacked_release(into: Path) -> Path:
  """This checkout's release archive, unpacked into INTO, which is empty."""
  archive = into / "release.tar"
  # The one use of the real library cache: its bytes are verified.
  program = REPOSITORY / "packaging" / "archive.py"
  succeeded(run(sys.executable, "-B", program, archive, "--tree", REPOSITORY))
  with tarfile.open(archive) as opened:
    opened.extractall(into, filter="data")
  [release] = [path for path in into.iterdir() if path.is_dir()]
  return release


@dataclass(frozen=True)
class Installation:
  """An executable to probe: IMAGE, built to name SOURCES, with its CLI. HIDDEN
  are the directories that made it, which no probe may see: the build's, and the
  modules of the SBCL that built it."""

  image: Path
  sources: str
  cli: Path
  hidden: tuple[Path, ...] = ()


@functools.cache
def built() -> Installation:
  """This checkout's archive, installed by its own installer, once for the run:
  prefix /usr below a staging directory, beside the build's."""
  temporary = tempfile.TemporaryDirectory()
  # Kept for every module of the run.
  atexit.register(temporary.cleanup)
  root = Path(temporary.name).resolve()
  build, staging = root / "build", root / "staging"
  build.mkdir()
  sbcl = shutil.which("sbcl-bare")
  assert sbcl, "sbcl-bare is not on PATH: run this in the development shell"
  install = unpacked_release(build) / "packaging" / "install"
  (build / "tmp").mkdir()
  # The umask shows that the installed modes do not depend on it.
  umasked = ("sh", "-c", 'umask 077; exec "$@"', "sh")
  # TMPDIR: the build's fasl cache is then in BUILD too.
  builder = {"SBCL": sbcl, "HOME": str(build), "TMPDIR": str(build / "tmp")}
  succeeded(run(*umasked, install, "/usr", staging, **builder))
  home = "(progn (princ (sb-ext:native-namestring (sb-int:sbcl-homedir-pathname))) (terpri))"
  asked = run(sbcl, "--non-interactive", "--no-sysinit", "--no-userinit", "--eval", home)
  succeeded(asked)
  modules = Path(asked.stdout.splitlines()[-1]).resolve()
  programs = staging / "usr" / "bin"
  return Installation(programs / "orrery-wm", SOURCES, programs / "orrery", (build, modules))


@functools.cache
def installation() -> Installation:
  """ORRERY_IMAGE, or else the one built here; with ORRERY_CLI, if set."""
  given = os.environ.get("ORRERY_IMAGE")
  cli = os.environ.get("ORRERY_CLI")
  if not given:
    here = built()
    return replace(here, cli=Path(cli).resolve()) if cli else here
  cli = cli or shutil.which("orrery")
  assert cli, "no orrery on PATH: set ORRERY_CLI"
  sources = os.environ.get("ORRERY_IMAGE_SOURCES", SOURCES)
  return Installation(Path(given).resolve(), sources, Path(cli).resolve())


class Sandbox:
  """bwrap with the root read-only, nothing of the user's session or home, TOOLS,
  by name or path, alone on PATH, and one writable directory, WORK, holding a home
  and a runtime directory."""

  def __init__(self, test: Test, installed: Installation, *tools: str) -> None:
    self.installed = installed
    self.work = temporary_directory(test)
    self.home, self.runtime, self.bin = (self.work / name for name in ("home", "runtime", "bin"))
    self.home.mkdir()
    self.runtime.mkdir(mode=0o700)
    self.bin.mkdir()
    for tool in tools:
      found = shutil.which(tool)
      assert found, f"{tool} is not on PATH"
      (self.bin / Path(tool).name).symlink_to(found)

  def command(
    self,
    *command: str | Path,
    visible: tuple[Path, ...] = (),
    covered: Mapping[str, Path] = {},
    variables: Mapping[str, str] = {},
  ) -> list[str]:
    """COMMAND in the sandbox, with VARIABLES, the files in VISIBLE readable and
    each file named in COVERED replaced by its stand-in."""
    # docker masks part of /proc, so no new one can be mounted in a container,
    # which itself holds nothing of the build: its /proc can be bound instead.
    bound = os.environ.get("ORRERY_SANDBOX_PROC") == "bind"
    proc = ["--ro-bind", "/proc", "/proc"] if bound else ["--proc", "/proc"]
    words: list[str | Path] = ["bwrap", "--ro-bind", "/", "/", "--dev", "/dev", *proc]
    for hidden in ("/home", "/tmp", "/run", *self.installed.hidden):
      words += ["--tmpfs", hidden]
    for path in (self.installed.image, self.installed.cli, *visible):
      words += ["--ro-bind", path, path]
    words += ["--bind", self.work, self.work, "--chdir", self.home]
    for file, stand_in in covered.items():
      words += ["--ro-bind", stand_in, file]
    words += ["--unshare-pid", "--die-with-parent", "--clearenv"]
    environment = {"HOME": str(self.home), "XDG_RUNTIME_DIR": str(self.runtime)}
    # A client's shell is not the user's login shell, which may be nologin.
    environment |= {"PATH": str(self.bin), "SHELL": "/bin/sh"}
    # Where a development shell keeps the C libraries and the fonts.
    for name in ("LD_LIBRARY_PATH", "FONTCONFIG_FILE"):
      if name in os.environ:
        environment[name] = os.environ[name]
    for name, value in (environment | dict(variables)).items():
      words += ["--setenv", name, value]
    return [str(word) for word in (*words, *command)]

  def run(
    self,
    *command: str | Path,
    visible: tuple[Path, ...] = (),
    covered: Mapping[str, Path] = {},
    variables: Mapping[str, str] = {},
  ) -> subprocess.CompletedProcess[str]:
    """Run COMMAND in the sandbox to its end. One that has to be killed raises."""
    return subprocess.run(
      self.command(*command, visible=visible, covered=covered, variables=variables),
      check=False,
      stdin=subprocess.DEVNULL,
      capture_output=True,
      text=True,
      errors="replace",
      timeout=60,
    )


# River with no screen, input device or GPU.
HEADLESS = {"WLR_BACKENDS": "headless", "WLR_RENDERER": "pixman", "WLR_LIBINPUT_NO_DEVICES": "1"}


class Session:
  """Orrery in SANDBOX, with INIT as the user's init.lisp, and its CLI."""

  def __init__(self, sandbox: Sandbox, init: str) -> None:
    write(sandbox.home, {".config/orrery/init.lisp": init})
    self.sandbox = sandbox
    self.socket = {"ORRERY_SOCKET": str(sandbox.runtime / "orrery.sock")}

  def orrery(self, *words: str) -> subprocess.CompletedProcess[str]:
    """Run the CLI with WORDS against this session."""
    return self.sandbox.run(self.sandbox.installed.cli, *words, variables=self.socket)

  def query(self, name: str) -> list[dict[str, Any]]:
    """The items the query NAME answers, none while nothing answers."""
    answered = self.orrery("--json", name)
    return json.loads(answered.stdout) if answered.returncode == 0 else []


class RiverSession(Session):
  """River, headless, in SANDBOX, with the image as its init command and INIT as
  the user's init.lisp. The image gets VARIABLES, sees the paths of VISIBLE, and
  is started again when it ends, STARTS times in all; after each it says
  "orrery: exit STATUS". Ready once orrery says startup is complete; ended with
  TEST, which kills bwrap and so everything in it."""

  def __init__(
    self,
    test: Test,
    sandbox: Sandbox,
    init: str = "",
    *,
    variables: Mapping[str, str] = {},
    visible: tuple[Path, ...] = (),
    starts: int = 1,
  ) -> None:
    super().__init__(sandbox, init)
    self.lines: list[str] = []
    self._ended = False
    self._said = threading.Condition()
    # River signals its init command as it leaves: the shell stays to report.
    command = (
      f"trap : TERM; for start in {' '.join(map(str, range(starts)))};"
      f""" do '{sandbox.installed.image}'; echo "orrery: exit $?"; done"""
    )
    river = ("river", "-no-xwayland", "-c", command)
    # The sandbox lasts while its first process does, so that one stays, reading
    # nothing, after river ends.
    waiting = ("/bin/sh", "-c", '"$@" </dev/null; read -r _', "sh")
    self.process = subprocess.Popen(
      sandbox.command(
        *waiting,
        *river,
        visible=visible,
        variables=HEADLESS | self.socket | dict(variables),
      ),
      stdin=subprocess.PIPE,
      stdout=subprocess.PIPE,
      stderr=subprocess.STDOUT,
      text=True,
      errors="replace",
    )
    self._reader = threading.Thread(target=self._read, daemon=True)
    self._reader.start()
    at_end_of(test, self.stop)
    # A first start may compile what the init file loads.
    ready = "orrery: startup-complete"
    self.wait_until(lambda: ready in self.lines or bool(self.exits()), "start", timeout=120)
    if ready not in self.lines or self.exits():
      raise AssertionError(f"the image ended before it was ready:\n{self.log()}")

  def _read(self) -> None:
    assert self.process.stdout
    for line in self.process.stdout:
      with self._said:
        self.lines.append(line.rstrip("\n"))
        self._said.notify_all()
    with self._said:
      self._ended = True
      self._said.notify_all()

  def log(self) -> str:
    return "\n".join(self.lines)

  def exits(self) -> list[str]:
    """The status of each start that has ended, oldest first."""
    said = "orrery: exit "
    return [line.removeprefix(said) for line in self.lines if line.startswith(said)]

  def wait_until(self, true: Callable[[], bool], what: str, timeout: float = 30) -> None:
    """Return once TRUE holds of what has been said."""
    with self._said:
      self._said.wait_for(lambda: true() or self._ended, timeout)
      if not true():
        raise AssertionError(f"no {what}:\n{self.log()}")

  def wait_for(self, line: str, count: int = 1, timeout: float = 30) -> None:
    """Return once river, or anything it runs, has said LINE COUNT times."""
    self.wait_until(lambda: self.lines.count(line) >= count, f"line {line!r}", timeout)

  def end_river(self) -> None:
    """Kill river, which then tells its clients and its init command nothing."""
    waiting = [self.process.pid]
    while waiting:
      pid = waiting.pop()
      command = Path(f"/proc/{pid}/cmdline").read_bytes().split(b"\0")[0]
      if Path(os.fsdecode(command)).name == "river":
        os.kill(pid, signal.SIGKILL)
        return
      for children in Path(f"/proc/{pid}/task").glob("*/children"):
        waiting += map(int, children.read_text().split())
    raise AssertionError(f"no river to end:\n{self.log()}")

  def stop(self) -> None:
    self.process.kill()
    self.process.wait()
    self._reader.join(10)
    for stream in (self.process.stdin, self.process.stdout):
      if stream:
        stream.close()


class Login(Session):
  """COMMAND, which runs orrery-session, as a login would, on a headless river in
  SANDBOX. The programs that would tell the user's own session are stand-ins.
  Ended with TEST, which kills bwrap and so everything in it."""

  def __init__(
    self,
    test: Test,
    sandbox: Sandbox,
    *command: str | Path,
    init: str = "",
    variables: Mapping[str, str] = {},
    visible: tuple[Path, ...] = (),
  ) -> None:
    super().__init__(sandbox, init)
    for name in ("dbus-update-activation-environment", "systemctl"):
      script(sandbox.bin / name, "#!/bin/sh\n")
    self.path = sandbox.home / ".local" / "state" / "orrery" / "session.log"
    environment = HEADLESS | self.socket | dict(variables)
    self.process = subprocess.Popen(
      sandbox.command(*command, visible=visible, variables=environment),
      stdin=subprocess.DEVNULL,
    )
    at_end_of(test, self.stop)

  def log(self) -> str:
    """The session log, which has all that the session says."""
    return self.path.read_text(errors="replace") if self.path.exists() else ""

  def said(self, text: str) -> list[str]:
    """The lines of the log that have TEXT."""
    return [line for line in self.log().splitlines() if text in line]

  def wait_until(self, true: Callable[[], bool], what: str, timeout: float = 30) -> None:
    """Return once TRUE holds; fail at TIMEOUT, or when the session has ended."""
    with contextlib.suppress(AssertionError):
      eventually(lambda: true() or self.process.poll() is not None, what, timeout)
    if not true():
      raise AssertionError(f"no {what}:\n{self.log()}")

  def wait_for(self, text: str, count: int = 1, timeout: float = 30) -> None:
    """Return once COUNT lines of the log have TEXT."""
    self.wait_until(lambda: len(self.said(text)) >= count, f"{count} of {text!r}", timeout)

  def status(self, timeout: float = 30) -> int:
    """The launcher's exit status, waited for."""
    try:
      return self.process.wait(timeout)
    except subprocess.TimeoutExpired:
      raise AssertionError(f"no end within {timeout} s:\n{self.log()}") from None

  def stop(self) -> None:
    self.process.kill()
    self.process.wait()
