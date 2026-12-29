"""The installed session (SL-057): the supervisor's faults with the installed
launcher and executable, a headless river and the shipped timings, and what the
executable says of a wheel on stock river. Slow: minutes.

ORRERY_SESSION names the launcher, ORRERY_IMAGE the executable beside it and
ORRERY_CLI the CLI. Without ORRERY_SESSION only the check on those names runs."""

import contextlib
import os
import re
import shutil
import socket
import sys
import time
import unittest
from collections.abc import Mapping
from datetime import datetime
from pathlib import Path

from support import (
  Installation,
  Login,
  RiverSession,
  Sandbox,
  Session,
  eventually,
  installation,
  run,
  script,
  temporary_directory,
)
from test_image import SESSION_TOOLS, free_port, offer_slynk, slynk_eval

SESSION = os.environ.get("ORRERY_SESSION")
needs_a_session = unittest.skipUnless(
  SESSION, "ORRERY_SESSION is not set: the installed launcher, to test its faults"
)


def slynk_port() -> dict[str, str]:
  """A free port for slynk, so that none meets a session of the user's."""
  return {"ORRERY_SLYNK_PORT": str(free_port())}


MANAGING = "orrery: managing"
COMPLETE = "orrery: startup-complete"
STARTED = "started manager"
# A start and what a user's init takes, well above any shipped timing.
LIMIT = 120


def installed_session() -> tuple[Path, Installation]:
  """The launcher and the installation it belongs to, each file named by path."""
  for name in ("ORRERY_SESSION", "ORRERY_IMAGE", "ORRERY_CLI"):
    path = os.environ.get(name)
    assert path, f"{name} is not set: name the installed file"
    assert os.access(path, os.X_OK), f"{name}: no program at {path}"
  launcher, installed = Path(os.environ["ORRERY_SESSION"]).resolve(), installation()
  # What the launcher runs when a login passes no --manager.
  beside = (launcher.parent / "orrery-wm").resolve()
  assert installed.image == beside, f"ORRERY_IMAGE is {installed.image}, not {beside}"
  return launcher, installed


def delays(login: Login) -> list[int]:
  """The delay before each next start that the log gives, each borne out by the
  times of the log's lines, which are whole seconds."""
  stamped = re.findall(r"^(\S+ \S+) orrery-session: (.*)", login.log(), re.MULTILINE)
  found: list[int] = []
  for number, (at, text) in enumerate(stamped):
    if match := re.search(r"next start in (\d+) s$", text):
      then = next(later for later, said in stamped[number:] if said.startswith(STARTED))
      took = (datetime.fromisoformat(then) - datetime.fromisoformat(at)).total_seconds()
      delay = int(match[1])
      if not delay <= took <= delay + 2:
        raise AssertionError(f"said {delay} s and took {took} s:\n{login.log()}")
      found.append(delay)
  return found


def windows(session: Session) -> set[tuple[int, str]]:
  """The id and identifier of each terminal's window."""
  listed = session.query("windows")
  return {(one["id"], one["identifier"]) for one in listed if one["app_id"] == "foot"}


def opened(session: Session, count: int) -> set[tuple[int, str]]:
  """Open COUNT terminals, and answer their windows once they are there."""
  for _ in range(count):
    session.orrery("spawn-terminal")
  eventually(lambda: len(windows(session)) == count, f"{count} foot windows")
  return windows(session)


class Selection(unittest.TestCase):
  def test_a_missing_executable_fails(self) -> None:
    here = temporary_directory(self)
    names = {
      "ORRERY_SESSION": "orrery-session",
      "ORRERY_IMAGE": "orrery-wm",
      "ORRERY_CLI": "orrery",
    }
    present = {
      variable: str(script(here / name, "#!/bin/sh\n")) for variable, name in names.items()
    }
    tests = str(Path(__file__).parent)
    for variable in ("ORRERY_SESSION", "ORRERY_IMAGE"):
      with self.subTest(variable):
        missing = str(here / "missing" / names[variable])
        paths = present | {variable: missing, "PYTHONPATH": tests}
        child = (sys.executable, "-B", "-m", "unittest", "test_installed_session.InstalledSession")
        result = run(*child, **paths)
        self.assertNotEqual(result.returncode, 0, result.stderr)
        self.assertIn(missing, result.stderr)
        self.assertNotIn("skipped", result.stderr)


@needs_a_session
class InstalledSession(unittest.TestCase):
  """Each test is a login of its own with the installed launcher."""

  launcher: Path
  installed: Installation

  @classmethod
  def setUpClass(cls) -> None:
    cls.launcher, cls.installed = installed_session()

  def sandbox(self) -> Sandbox:
    return Sandbox(self, self.installed, *SESSION_TOOLS, "python3")

  def login(
    self,
    init: str = "",
    *arguments: str | Path,
    sandbox: Sandbox | None = None,
    variables: Mapping[str, str] = {},
    visible: tuple[Path, ...] = (),
  ) -> Login:
    return Login(
      self,
      sandbox or self.sandbox(),
      self.launcher,
      *arguments,
      init=init,
      variables=slynk_port() | dict(variables),
      visible=(self.launcher.parent, *visible),
    )

  def assert_given_up(self, login: Login) -> None:
    """The session ends itself at the third failure, after both delays."""
    self.assertEqual(login.status(LIMIT), 1, login.log())
    self.assertTrue(login.said("orrery failed too often; ending the session"), login.log())
    self.assertEqual(delays(login), [1, 5], login.log())
    self.assertEqual(len(login.said(STARTED)), 3, login.log())

  def test_a_long_init_finishes(self) -> None:
    login = self.login("(sleep 45)")
    login.wait_for(MANAGING, timeout=LIMIT)
    managing = time.monotonic()
    login.wait_for(COMPLETE, timeout=LIMIT)
    # To the second: each line is seen a little after it is said.
    self.assertGreaterEqual(round(time.monotonic() - managing), 45)
    self.assertEqual(len(login.said(STARTED)), 1, login.log())

  def test_quick_stops_keep_the_windows(self) -> None:
    sandbox = self.sandbox()
    port, sly = offer_slynk(sandbox)
    variables = {"ORRERY_SLYNK_PORT": str(port)}
    login = self.login(sandbox=sandbox, variables=variables, visible=(sly,))
    login.wait_for(COMPLETE, timeout=LIMIT)
    before = opened(login, 2)
    for count in (2, 3, 4):
      # The process may end before slynk has answered.
      with contextlib.suppress(AssertionError, ConnectionError):
        slynk_eval(port, "(orrery:stop)")
      login.wait_for(COMPLETE, count, timeout=LIMIT)
    self.assertEqual(windows(login), before, login.log())
    self.assertEqual(len(login.said(STARTED)), 4, login.log())
    self.assertEqual(delays(login), [0, 0, 0], login.log())

  def test_repeated_quits_cost_nothing(self) -> None:
    login = self.login()
    login.wait_for(COMPLETE, timeout=LIMIT)
    before = opened(login, 1)
    for count in range(2, 7):
      self.assertEqual(login.orrery("quit").returncode, 0, login.log())
      login.wait_for(COMPLETE, count, timeout=LIMIT)
    self.assertEqual(windows(login), before, login.log())
    self.assertEqual(delays(login), [0] * 5, login.log())
    login.orrery("exit-session")
    self.assertEqual(login.status(), 0, login.log())

  def test_an_init_that_stops_reaches_the_limit(self) -> None:
    self.assert_given_up(self.login("(orrery:stop)"))

  def test_both_failure_limits_end_the_session(self) -> None:
    with self.subTest("three crashes after managing"):
      sandbox = self.sandbox()
      script(sandbox.home / ".config" / "orrery" / "ready", '#!/bin/sh\n: >"$HOME/managing"\n')
      login = self.login(CRASHES_MANAGING, sandbox=sandbox)
      self.assert_given_up(login)
      self.assertEqual(len(login.said("status 3 after managing")), 3, login.log())
    with self.subTest("three starts that never manage"):
      sandbox = self.sandbox()
      # A display that takes a connection and never answers.
      deaf = socket.socket(socket.AF_UNIX)
      self.addCleanup(deaf.close)
      deaf.bind(str(sandbox.runtime / "deaf"))
      deaf.listen()
      manager = script(sandbox.home / "manager", HANGS_CRASHES_HANGS % self.installed.image)
      login = self.login("", "--manager", manager, sandbox=sandbox)
      self.assert_given_up(login)
      self.assertEqual(len(login.said("not managing after 30 s")), 2, login.log())
      self.assertEqual(len(login.said("before managing")), 3, login.log())


# A crash that no handler sees. init.lisp can run before the managing line is
# written, so it first waits for the ready hook, which the supervisor runs once
# it has read that line.
CRASHES_MANAGING = """(loop until (probe-file "managing") do (sleep 0.05))
(delete-file "managing")
(sb-ext:exit :code 3 :abort t)
"""

# The installed executable, whose second start is told of a display that is not
# there, and the others of the one that never answers.
HANGS_CRASHES_HANGS = """#!/bin/sh
start=1
while [ -e "$0.$start" ]; do start=$((start + 1)); done
: >"$0.$start"
display=deaf
[ $start != 2 ] || display=absent
exec env WAYLAND_DISPLAY=$display '%s'
"""

# A wheel no default binds, so a warning that names it is the test's doing.
WHEEL = "Super+Ctrl+Alt+WheelDown"
WHEEL_INIT = f"""(orrery:bind "{WHEEL}" 'orrery:focus-left)"""
NO_AXES = "river offers no river_axis_bindings_v1"


@needs_a_session
class WheelsOnStockRiver(unittest.TestCase):
  """The installed executable with a wheel bound, on stock river."""

  installed: Installation
  stock: str

  @classmethod
  def setUpClass(cls) -> None:
    _, cls.installed = installed_session()
    prefix = os.environ.get("ORRERY_STOCK_RIVER")
    assert prefix, "ORRERY_STOCK_RIVER is not set: the prefix of a stock river"
    cls.stock = f"{prefix}/bin/river"
    assert os.access(cls.stock, os.X_OK), f"ORRERY_STOCK_RIVER: no program at {cls.stock}"

  def session(self, river: str) -> RiverSession:
    tools = [tool for tool in SESSION_TOOLS if tool != "river"]
    sandbox = Sandbox(self, self.installed, river, *tools)
    return RiverSession(self, sandbox, WHEEL_INIT, variables=slynk_port())

  def test_the_wheel_is_named_as_left_out(self) -> None:
    session = self.session(self.stock)

    def naming() -> list[str]:
      return [line for line in session.lines if NO_AXES in line and WHEEL in line]

    session.wait_until(lambda: bool(naming()), "warning that names the wheel")
    version = run(self.stock, "-version")
    warnings = [line for line in session.lines if NO_AXES in line]
    said = [f"river {(version.stdout + version.stderr).strip()} at {self.stock}", *warnings]
    print("", *said, sep="\n", file=sys.stderr)
    self.assertEqual(len(naming()), 1, session.log())

  def test_a_river_with_the_protocol_says_nothing(self) -> None:
    river = shutil.which("river")
    if not river or os.path.samefile(river, self.stock):
      self.skipTest("no river on PATH but the stock one")
    session = self.session(river)
    self.assertEqual([line for line in session.lines if NO_AXES in line], [], session.log())
