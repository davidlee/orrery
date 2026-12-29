"""packaging/orrery_session.py, the session supervisor (SL-057).

The decisions are tested as functions. Everything else runs the program in a
temporary directory: its own runtime, config, state and home directories, an
environment built from nothing, and a PATH that holds only stand-ins for river,
orrery and the session's programs. Signals go only to processes a test or its
stand-in river started, by pid, and every stand-in ends itself after a time."""

import inspect
import json
import os
import signal
import stat
import subprocess
import sys
import time
import unittest
from collections.abc import Callable
from dataclasses import astuple
from pathlib import Path

from support import REPOSITORY, script, temporary_directory

PACKAGING = REPOSITORY / "packaging"
sys.path.insert(0, str(PACKAGING))

import orrery_session as supervisor  # noqa: E402  # pyright: ignore[reportMissingImports]

LIMIT = 10
# what a test shortens; the rest stays as shipped
QUICK = {"poll": 0.02, "grace": 0.3, "reap": 0.3, "delays": (0.05, 0.1), "hello": 5.0}

# The status of every failed session. Not 1: SDDM 0.21 takes that for a failed login, and
# leaves a black screen in place of its greeter.
FAILED = 2

MANAGING = "say orrery: managing wayland-test"
COMPLETE = "say orrery: startup-complete"
RUNS = [MANAGING, COMPLETE, "wait"]
DBUS = "dbus-update-activation-environment"
PUBLISHED = [
  "WAYLAND_DISPLAY",
  "DISPLAY",
  "XDG_CURRENT_DESKTOP",
  "XDG_SESSION_TYPE",
  "ORRERY_SOCKET",
]
SHOW = ["systemctl", "--user", "show-environment"]
OURS = "WAYLAND_DISPLAY=wayland-test\n"


def alive(pid: int) -> bool:
  try:
    return Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[0] != "Z"
  except OSError:
    return False


COMMON = """\
#!{python} -S
import json, os, signal, subprocess, sys, time
from pathlib import Path
signal.alarm(30)
ROOT = Path(os.environ["STAND_INS"])
EVENTS = ROOT / "events"

def record(what):
  with open(EVENTS, "a") as events:
    print(ROLE, os.getpid(), what, file=events)

def events():
  return EVENTS.read_text().splitlines() if EVENTS.exists() else []
"""

# Runs -c COMMAND as river does its init: in a session of its own, which it
# signals when told to end. A file in the root tells it to do something else.
RIVER = """
ROLE = "river"
record("start")
behaviour = os.environ.get("RIVER", "")
if behaviour == "fail":
  sys.exit(3)
if behaviour == "stubborn":
  signal.signal(signal.SIGTERM, signal.SIG_IGN)
init = None
if behaviour != "mute":
  init = subprocess.Popen(["/bin/sh", "-c", sys.argv[2]], start_new_session=True,
                          env=os.environ | {"WAYLAND_DISPLAY": "wayland-test"})
  (ROOT / "init").write_text(str(init.pid))

def end(*_):
  record("term")
  if init:
    os.killpg(init.pid, signal.SIGTERM)
  sys.exit(0)

if behaviour != "stubborn":
  signal.signal(signal.SIGTERM, end)
dropped = False
while True:
  if (ROOT / "logout").exists():
    sys.exit(0)
  if (ROOT / "crash").exists():
    os.kill(os.getpid(), signal.SIGKILL)
  if (ROOT / "drop").exists() and not dropped:
    init.kill()
    dropped = True
  time.sleep(0.02)
"""

# Every other program: does the steps PLANS has for this start of its role.
ACTOR = """
ROLE = {"orrery-wm": "manager", "ready": "hook"}.get(Path(__file__).name, Path(__file__).name)
HOLD = "import os, signal, sys, time; signal.alarm(30)\\nwhile os.path.exists(sys.argv[1]): " \\
  "time.sleep(0.05)"

earlier = [line.split()[1] for line in events()
           if line.startswith(ROLE + " ") and line.endswith(" start")]
if any(alive(pid) for pid in earlier):
  record("overlap")
record("start")
record("ran " + json.dumps(sys.argv[1:]))
(ROOT / (ROLE + ".env")).write_text(json.dumps(dict(os.environ)))
if ROLE == "systemctl" and "show-environment" in sys.argv:
  if "USER_MANAGER" not in os.environ:
    sys.exit(1)
  print(os.environ["USER_MANAGER"], end="", flush=True)
plans = json.loads(os.environ["PLANS"]).get(ROLE, [[]])
for step in plans[min(len(earlier), len(plans) - 1)]:
  action, _, argument = step.partition(" ")
  if action == "say":
    print(argument, file=sys.stderr, flush=True)
  elif action == "sleep":
    time.sleep(float(argument))
  elif action == "exit":
    sys.exit(int(argument))
  elif action == "stubborn":
    signal.signal(signal.SIGTERM, signal.SIG_IGN)
  elif action == "hold":
    subprocess.Popen([sys.executable, "-c", HOLD, str(ROOT)], start_new_session=True)
  elif action == "await":
    # "COUNT ROLE WHAT": until that many such events
    count, role, what = argument.split(" ", 2)
    while sum(line.split(" ", 2)[::2] == [role, what] for line in events()) < int(count):
      time.sleep(0.02)
  record(step)
  if action == "wait":
    while True:
      signal.pause()
  if action == "flood":
    while True:
      os.write(2, b"x" * 4095 + b"\\n")
"""

LAUNCHER = """\
#!{python}
import signal, sys
signal.alarm(30)  # both modes end themselves, so that a broken one leaves nothing
sys.path.insert(0, {packaging!r})
import orrery_session as session
{before}
sys.exit(session.main(session.Timings(**{timings!r})))
"""


# for a launcher: a child whose program ends in the name given is never reaped
UNREAPABLE = """
class Unreapable(session.subprocess.Popen):
  def poll(self):
    return None if self.args[0].endswith("{}") else super().poll()
session.subprocess.Popen = Unreapable
"""


def wait_until(done: Callable[[], bool], what: str) -> None:
  end = time.monotonic() + LIMIT
  while not done():
    if time.monotonic() > end:
      raise AssertionError(f"waited {LIMIT} s for {what}")
    time.sleep(0.02)


def lines_with(path: Path, text: str) -> list[str]:
  if not path.exists():
    return []
  return [line for line in path.read_text(errors="replace").splitlines() if text in line]


def wait_for(path: Path, text: str, count: int = 1) -> None:
  """Wait until COUNT lines of the file at PATH have TEXT."""
  wait_until(lambda: len(lines_with(path, text)) >= count, f"{count} of {text!r} in {path.name}")


class Session:
  """A launcher and its stand-ins in a directory of their own."""

  def __init__(
    self,
    test: unittest.TestCase,
    *manager: list[str],
    hook: list[str] | None = None,
    river: str = "",
    before: str = "",
    tools: dict[str, list[list[str]]] | None = None,
    user_manager: str | None = OURS,
    **timings: object,
  ):
    self.test = test
    self.process: subprocess.Popen[bytes] | None = None
    self.root = temporary_directory(test)
    directories = {name: self.root / name for name in ("bin", "run", "config", "state", "home")}
    for directory in directories.values():
      directory.mkdir()
    self.bin, self.runtime = directories["bin"], directories["run"]
    common = COMMON.format(python=sys.executable)
    script(self.bin / "river", common + RIVER)
    actor = common + inspect.getsource(alive) + ACTOR
    for name in ("orrery-wm", DBUS, "systemctl"):
      script(self.bin / name, actor)
    self.launcher = self.bin / "orrery-session"
    script(
      self.launcher,
      LAUNCHER.format(
        python=sys.executable,
        packaging=str(PACKAGING),
        before=before,
        timings=QUICK | timings,
      ),
    )
    self.events = self.root / "events"
    self.log = directories["state"] / "orrery" / "session.log"
    self.hook = directories["config"] / "orrery" / "ready"
    if hook is not None:
      script(self.hook, actor)
    plans = {"manager": list(manager) or [RUNS], "hook": [hook or []]} | (tools or {})
    self.environment = {
      "PATH": str(self.bin),
      "HOME": str(directories["home"]),
      "XDG_RUNTIME_DIR": str(self.runtime),
      "XDG_CONFIG_HOME": str(directories["config"]),
      "XDG_STATE_HOME": str(directories["state"]),
      "PYTHONDONTWRITEBYTECODE": "1",
      "STAND_INS": str(self.root),
      "PLANS": json.dumps(plans),
      "RIVER": river,
    }
    if user_manager is not None:
      self.environment["USER_MANAGER"] = user_manager
    test.addCleanup(self.close)

  def start(self, *arguments: str) -> "Session":
    with (self.root / "stderr").open("wb") as stderr:
      self.process = subprocess.Popen(
        [self.launcher, *arguments],
        env=self.environment,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=stderr,
      )
    return self

  def pids(self, role: str = "", what: str = "start") -> list[int]:
    words = [line.split(" ", 2) for line in lines_with(self.events, role)]
    return [int(pid) for name, pid, did in words if did == what and name.startswith(role)]

  def await_event(self, role: str, what: str = "start", count: int = 1) -> None:
    wait_until(lambda: len(self.pids(role, what)) >= count, f"{count} of {role} {what}")

  def calls(self) -> list[list[str]]:
    """The programs of the session's environment that ran, with their arguments."""
    words = [line.split(" ", 3) for line in lines_with(self.events, " ran ")]
    return [[name, *json.loads(rest)] for name, _, _, rest in words if name in (DBUS, "systemctl")]

  def given(self, role: str) -> dict[str, str]:
    """The environment the latest ROLE was started with."""
    return json.loads((self.root / f"{role}.env").read_text())

  def tell_river(self, what: str) -> None:
    (self.root / what).touch()

  def signal(self, number: int = signal.SIGTERM) -> None:
    assert self.process
    self.process.send_signal(number)

  def stop(self, status: int = 0) -> None:
    """Once orrery runs, end the session as a logout does."""
    self.await_event("manager", "wait")
    self.signal()
    self.end(status)

  def end(self, status: int = 0, left: tuple[str, ...] = (), raised: str = "") -> None:
    """Wait for the launcher and all it started to end, and check what holds of
    every session."""
    assert self.process
    ended = self.process.wait(LIMIT)
    init = self.root / "init"  # the supervisor's pid, which the outer mode does not wait for
    wait_until(
      lambda: (
        not (init.exists() and alive(int(init.read_text()))) and not any(map(alive, self.pids()))
      ),
      "the supervisor's and the stand-ins' end",
    )
    said = (self.root / "stderr").read_text()
    self.test.assertEqual(ended, status, said)
    if raised:
      self.test.assertIn(raised, said)
    else:
      self.test.assertEqual(said, "")
    self.test.assertEqual(self.pids(what="overlap"), [], "a replacement overlapped")
    self.test.assertEqual(os.listdir(self.runtime), list(left))

  def close(self) -> None:
    if self.process and self.process.poll() is None:
      self.process.terminate()
      try:
        self.process.wait(LIMIT)
      except subprocess.TimeoutExpired:
        self.process.kill()
        self.process.wait()


class Decision(unittest.TestCase):
  def failures(self, *events: tuple[float, bool]) -> list[float | None]:
    """The delay after each failure, each given as its time and whether that
    child had reached managing."""
    history, delays = supervisor.History(), []
    for now, ready in events:
      if ready:
        history = supervisor.managing(history)
      history, delay = supervisor.after_failure(history, now, ready, supervisor.Timings())
      delays.append(delay)
    return delays

  def test_the_shipped_timings_are_the_designs(self):
    self.assertEqual(astuple(supervisor.Timings()), (0.1, 2, 2, 30, 30, (1, 5), 30, 3, 2))

  def test_the_designs_example_ends_the_session(self):
    self.assertEqual(self.failures((30, False), (32, False), (67, False)), [1, 5, None])

  def test_managing_clears_the_consecutive_count(self):
    self.assertEqual(self.failures((30, False), (32, False), (67, True)), [1, 5, 1])
    history = supervisor.History()
    for now in (30, 32):
      history, _ = supervisor.after_failure(history, now, False, supervisor.Timings())
    _, delay = supervisor.after_failure(
      supervisor.managing(history), 100, False, supervisor.Timings()
    )
    self.assertEqual(delay, 1)

  def test_three_quick_crashes_after_readiness_end_the_session(self):
    self.assertEqual(self.failures((1, True), (3, True), (9, True)), [1, 5, None])
    self.assertEqual(self.failures((1, True), (3, True), (40, True)), [1, 5, 1])


class Bounded(unittest.TestCase):
  def test_a_stubborn_hook_is_killed_and_reaped(self):
    # a second managing line replaces the hook; the manager goes on talking
    manager = [MANAGING, "await 1 hook stubborn", MANAGING, "say meanwhile", COMPLETE, "wait"]
    session = Session(self, manager, hook=["stubborn", "wait"], grace=1.0).start()
    session.await_event("hook", "wait", count=2)
    log = session.log.read_text()
    self.assertLess(log.index("meanwhile"), log.index("killing hook"))
    self.assertEqual(len(session.pids("hook")), 2)
    session.signal()
    session.end()
    wait_for(session.log, "killing hook", count=2)

  def test_a_stubborn_manager_is_killed_and_reaped(self):
    session = Session(self, ["stubborn", "wait"], RUNS, readiness=0.5).start()
    session.await_event("manager", "wait", count=2)
    wait_for(session.log, "killing manager")
    session.signal()
    session.end()

  def test_a_stubborn_river_is_killed_and_reaped(self):
    session = Session(self, river="stubborn").start()
    session.await_event("manager", "wait")
    session.signal()
    session.end(status=FAILED)
    wait_for(session.log, "killing river")


class Ending(unittest.TestCase):
  def test_a_signal_during_a_retry_delay_ends_river(self):
    for number in (signal.SIGTERM, signal.SIGHUP, signal.SIGINT):
      with self.subTest(signal=signal.Signals(number).name):
        session = Session(self, ["exit 1"], delays=(20, 20)).start()
        wait_for(session.log, "next start in 20 s")
        session.signal(number)
        session.end()
        self.assertEqual(len(session.pids("river", "term")), 1)
        self.assertEqual(len(session.pids("manager")), 1)

  def test_a_lost_supervisor_ends_the_session_with_stderr_held_open(self):
    session = Session(self, ["hold", "exit 1"], ["hold", *RUNS]).start()
    # the first manager's exit is seen although its stderr stays open
    session.await_event("manager", "wait")
    session.tell_river("drop")
    session.end()
    wait_for(session.log, "lost the supervisor")

  def test_a_killed_river_leaves_no_child(self):
    with self.subTest("while the hook runs"):
      session = Session(self, hook=["wait"]).start()
      session.await_event("hook", "wait")
      session.tell_river("crash")
      session.end(status=FAILED)
      self.assertEqual(len(session.pids("manager")), 1)
    with self.subTest("during a retry"):
      session = Session(self, ["exit 1"], delays=(20, 20)).start()
      wait_for(session.log, "next start in 20 s")
      session.tell_river("crash")
      session.end(status=FAILED)
      wait_for(session.log, "shutting down")
      self.assertEqual(len(session.pids("manager")), 1)

  def test_a_supervisor_that_cannot_connect_starts_nothing(self):
    session = Session(self)
    session.start("--supervise", str(session.root / "nowhere")).end(status=FAILED)
    self.assertEqual(session.pids(), [])

  def test_an_error_in_the_outer_mode_ends_river(self):
    failing = """
import os
step = session.Outer.step
def failing(self, now):
  if os.path.exists(os.environ["STAND_INS"] + "/fail"):
    raise RuntimeError("injected")
  return step(self, now)
session.Outer.step = failing
"""
    session = Session(self, before=failing).start()
    session.await_event("manager", "wait")
    (session.root / "fail").touch()
    session.end(status=FAILED, raised="RuntimeError: injected")
    self.assertEqual(len(session.pids("river", "term")), 1)


class Restarting(unittest.TestCase):
  def test_a_manager_that_cannot_be_started_ends_the_session(self):
    session = Session(self)
    (session.bin / "orrery-wm").unlink()
    session.start().end(status=FAILED)
    self.assertEqual(len(lines_with(session.log, "cannot start manager")), 3)
    wait_for(session.log, "ending the session")

  def test_an_early_stop_on_each_launch_reaches_the_limit(self):
    # a restart is free only after both lines: River refuses a manager while the
    # old one is leaving, and it then exits 0
    for lines, stage in (([MANAGING], "after"), ([COMPLETE], "before"), ([], "before")):
      with self.subTest(lines=lines):
        session = Session(self, [*lines, "exit 0"]).start()
        session.end(status=FAILED)
        self.assertEqual(len(session.pids("manager")), 3)
        wait_for(session.log, f"status 0 {stage} managing", count=3)
        wait_for(session.log, "ending the session")

  def test_a_slow_init_has_no_deadline(self):
    session = Session(self, [MANAGING, "sleep 1", COMPLETE, "wait"], readiness=0.6).start()
    session.await_event("manager", "wait")
    session.signal()
    session.end()
    self.assertEqual(len(session.pids("manager")), 1)

  def test_clean_restarts_cost_nothing(self):
    quits = [MANAGING, COMPLETE, "exit 0"]
    early = [COMPLETE, MANAGING, "exit 0"]
    session = Session(self, quits, early, quits, early, quits, RUNS, delays=(20, 20)).start()
    session.await_event("manager", "wait")
    self.assertEqual(len(session.pids("manager")), 6)
    session.signal()
    session.end()

  def test_lines_left_in_the_pipe_at_exit_count(self):
    # more than a turn reads, all written and the manager ended while the
    # supervisor is paused, so that it sees the end with the lines still unread.
    # Less than 8 KiB, all that a new pipe holds for a user who has many open
    late = ["await 1 test go", "say " + "x" * 6000, MANAGING, COMPLETE, "exit 0"]
    session = Session(self, late, RUNS, delays=(20, 20)).start()
    session.await_event("manager")
    supervisor_pid = int((session.root / "init").read_text())
    (manager,) = session.pids("manager")
    os.kill(supervisor_pid, signal.SIGSTOP)
    try:
      with session.events.open("a") as events:
        print("test 0 go", file=events)
      wait_until(lambda: not alive(manager), "the manager's end")
    finally:
      os.kill(supervisor_pid, signal.SIGCONT)
    session.await_event("manager", "wait")
    session.signal()
    session.end()

  def test_reaching_managing_forgets_the_unready_starts(self):
    slow = ["sleep 0.3", "exit 1"]
    quits = [MANAGING, COMPLETE, "exit 0"]
    session = Session(self, slow, slow, quits, ["exit 1"], RUNS, window=0.2).start()
    session.await_event("manager", "wait")
    session.signal()
    session.end()

  def test_a_missing_hello_ends_river(self):
    session = Session(self, river="mute", hello=0.3).start()
    session.end(status=FAILED)
    wait_for(session.log, "no hello")
    self.assertEqual(len(session.pids("river", "term")), 1)


class Logging(unittest.TestCase):
  def test_the_log_has_the_first_line(self):
    session = Session(self, ["say cannot load libwayland", "exit 1"], RUNS).start()
    session.await_event("manager", "wait")
    wait_for(session.log, "cannot load libwayland")
    session.signal()
    session.end()

  def test_an_old_managing_line_counts_for_nothing(self):
    session = Session(self, ["wait"], RUNS, readiness=0.5)
    session.log.parent.mkdir()
    session.log.write_text("orrery: managing wayland-old\n")
    session.start().await_event("manager", "wait", count=2)
    session.signal()
    session.end()

  def test_a_log_on_a_full_device_leaves_a_normal_session(self):
    session = Session(self)
    session.log.parent.mkdir()
    session.log.symlink_to("/dev/full")
    session.start().stop()
    self.assertIn("unset-environment", session.calls()[-1])


class Hook(unittest.TestCase):
  def test_one_hook_after_many_restarts(self):
    quits = [[MANAGING, COMPLETE, f"await {n} hook wait", "exit 0"] for n in range(1, 5)]
    last = [MANAGING, COMPLETE, "await 5 hook wait", "wait"]
    session = Session(self, *quits, last, hook=["wait"]).start()
    session.await_event("manager", "wait")
    self.assertEqual(len(session.pids("hook")), 5)
    self.assertEqual(sum(map(alive, session.pids("hook"))), 1)
    session.stop()

  def test_the_hook_gets_the_users_environment(self):
    saved = {
      "LD_LIBRARY_PATH": "/wrapper",
      "ORRERY_HAD_LD_LIBRARY_PATH": "1",
      "ORRERY_OLD_LD_LIBRARY_PATH": "/a:/b",
      "ASDF": "wrapper",
      "ORRERY_HAD_ASDF": "1",
      "ORRERY_OLD_ASDF": "",
      "CL_SOURCE_REGISTRY": "wrapper",
      "ORRERY_HAD_CL_SOURCE_REGISTRY": "0",
      "ORRERY_OLD_CL_SOURCE_REGISTRY": "",
      "KEPT": "as it is",
    }
    session = Session(self, [MANAGING, "await 1 hook wait", "wait"], hook=["wait"])
    session.environment |= saved
    session.start().await_event("hook", "wait")
    hook, manager = session.given("hook"), session.given("manager")
    self.assertEqual(
      [hook["LD_LIBRARY_PATH"], hook["ASDF"], hook["KEPT"]], ["/a:/b", "", "as it is"]
    )
    self.assertNotIn("CL_SOURCE_REGISTRY", hook)
    self.assertEqual([name for name in hook if name.startswith(("ORRERY_HAD_", "ORRERY_OLD_"))], [])
    self.assertEqual({name: manager.get(name) for name in saved}, saved)
    for name in ("ORRERY_SOCKET", "XDG_CURRENT_DESKTOP", "XDG_SESSION_TYPE"):
      self.assertEqual(hook[name], manager[name])
    session.stop()

  def test_a_hook_that_cannot_run_or_fails_changes_nothing(self):
    cases = {
      "absent": (None, "no ready hook at"),
      "not executable": (["wait"], "cannot start hook"),
      "failing": (["exit 3"], "the hook ended with status 3"),
    }
    for name, (hook, said) in cases.items():
      with self.subTest(name):
        session = Session(self, hook=hook)
        if name == "not executable":
          session.hook.chmod(0o644)
        wait_for(session.start().log, said)
        session.stop()
        self.assertEqual(len(session.pids("manager")), 1)


class Environment(unittest.TestCase):
  def published(self, *names: str, systemd: bool = True) -> list[str]:
    return [DBUS, *(["--systemd"] if systemd else []), *names]

  def cleared(self, *names: str) -> list[list[str]]:
    return [
      [DBUS, *(f"{name}=" for name in names)],
      ["systemctl", "--user", "unset-environment", *names],
    ]

  def test_the_environment_is_published_and_cleared(self):
    without_display = [name for name in PUBLISHED if name != "DISPLAY"]
    for display, names in ((":7", PUBLISHED), (None, without_display)):
      with self.subTest(display=display):
        session = Session(self)
        if display:
          session.environment["DISPLAY"] = display
        session.start().stop()
        self.assertEqual(
          session.calls(), [SHOW, self.published(*names), SHOW, *self.cleared(*names)]
        )
        events = session.events.read_text()
        self.assertLess(events.index(f"{DBUS} "), events.index("manager "))
        given = session.given(DBUS)
        self.assertEqual(given["XDG_CURRENT_DESKTOP"], "orrery:river")
        self.assertEqual(given["XDG_SESSION_TYPE"], "wayland")
    names = without_display
    cases = {
      "no systemctl": (
        "systemctl",
        [self.published(*names, systemd=False), self.cleared(*names)[0]],
      ),
      "no dbus tool": (DBUS, [SHOW, SHOW, self.cleared(*names)[1]]),
    }
    for name, (missing, calls) in cases.items():
      with self.subTest(name):
        session = Session(self)
        (session.bin / missing).unlink()
        session.start().stop()
        self.assertEqual(session.calls(), calls)
        wait_for(session.log, f"{missing} failed")
    with self.subTest("no user manager"):
      session = Session(self, user_manager=None)
      session.start().stop()
      self.assertEqual(
        session.calls(),
        [SHOW, self.published(*names, systemd=False), SHOW, self.cleared(*names)[0]],
      )
    with self.subTest("a tool that hangs"):
      session = Session(self, tools={DBUS: [["sleep 20"], []]}, publish=0.3)
      session.start().stop()
      wait_for(session.log, "timed out")
    with self.subTest("after too many failures, while river ends its init's group"):
      session = Session(self, ["exit 1"], tools={DBUS: [[], ["sleep 0.5"]]})
      session.start().end(status=FAILED)
      self.assertEqual(session.calls()[-2:], self.cleared(*names))
      self.assertEqual(len(session.pids(DBUS, "sleep 0.5")), 1)

  def test_another_displays_values_are_left(self):
    session = Session(self, user_manager="WAYLAND_DISPLAY=wayland-9\n")
    session.start().stop()
    names = [name for name in PUBLISHED if name != "DISPLAY"]
    self.assertEqual(session.calls(), [SHOW, self.published(*names), SHOW])
    wait_for(session.log, "another session")

  def test_a_users_control_socket_path_is_kept(self):
    for value, kept in (("/elsewhere/my.sock", True), (None, False), ("", False)):
      with self.subTest(value=value):
        session = Session(self)
        if value is not None:
          session.environment["ORRERY_SOCKET"] = value
        session.start().stop()
        default = str(session.runtime / "orrery-wayland-test.sock")
        self.assertEqual(session.given("manager")["ORRERY_SOCKET"], value if kept else default)

  def test_the_supervisor_leaves_control_sockets_alone(self):
    session = Session(self)
    control = session.runtime / "orrery-wayland-test.sock"
    control.write_text("another's")
    session.start().await_event("manager", "wait")
    session.signal()
    session.end(left=(control.name,))
    self.assertEqual(control.read_text(), "another's")


class Deadlines(unittest.TestCase):
  def test_a_hung_start_is_ended_at_its_deadline(self):
    session = Session(self, ["wait"], RUNS, readiness=0.5).start()
    session.await_event("manager", "wait", count=2)
    session.signal()
    session.end()
    self.assertEqual(len(lines_with(session.log, "not managing after")), 1)
    self.assertEqual(len(lines_with(session.log, "next start in")), 1)

  def test_a_managing_line_after_the_deadline_counts_for_nothing(self):
    late = ["stubborn", "sleep 0.8", MANAGING, "wait"]
    session = Session(self, late, RUNS, readiness=0.5, grace=1.0).start()
    session.await_event("manager", "wait", count=2)
    session.signal()
    session.end()
    wait_for(session.log, "signal SIGKILL before managing")

  def test_steady_output_delays_no_timer(self):
    session = Session(self, ["stubborn", "flood"], RUNS, readiness=0.3).start()
    session.await_event("manager", "wait")
    session.signal()
    session.end()
    self.assertEqual(len(session.pids("manager", "flood")), 1)

  def test_a_child_that_cannot_be_reaped_ends_the_session(self):
    with self.subTest("manager"):
      session = Session(self, ["wait"], before=UNREAPABLE.format("orrery-wm"), readiness=0.5)
      session.start().end()
      (pid,) = session.pids("manager")
      wait_for(session.log, f"manager (pid {pid}) cannot be reaped")
      self.assertIn("unset-environment", session.calls()[-1])
    with self.subTest("river"):
      # the launcher still sends it KILL, so nothing survives
      session = Session(self, before=UNREAPABLE.format("river"))
      session.start().stop(status=FAILED)
      (pid,) = session.pids("river")
      wait_for(session.log, f"river (pid {pid}) cannot be reaped")

  def test_the_runtime_directory_is_removed(self):
    with self.subTest("logout"):
      session = Session(self).start()
      session.await_event("manager", "wait")
      (directory,) = session.runtime.iterdir()
      self.assertEqual(stat.S_IMODE(directory.stat().st_mode), 0o700)
      self.assertEqual(list(directory.iterdir()), [], "the socket keeps no name")
      session.tell_river("logout")
      session.end()
    with self.subTest("a river that fails"):
      Session(self, river="fail").start().end(status=FAILED)
    with self.subTest("no river"):
      session = Session(self)
      (session.bin / "river").unlink()
      session.start().end(status=FAILED)
      wait_for(session.log, "cannot start river")
    with self.subTest("no runtime directory"):
      session = Session(self)
      del session.environment["XDG_RUNTIME_DIR"]
      session.start().end(status=FAILED)
      wait_for(session.log, "XDG_RUNTIME_DIR")
