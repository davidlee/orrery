#!/usr/bin/env python3
"""orrery-session: an orrery login session.

The outer mode runs River once and ends the session: it always returns control to
whatever started it. River runs the supervisor mode as its init, which runs
orrery and starts it again while River lives. The two share one connection: the
supervisor says hello, and exhaust when orrery has failed too often; its end is
the order to shut down. The supervisor also publishes the session's variables to
D-Bus activation and the systemd user manager, and clears them when it ends."""

import argparse
import contextlib
import os
import selectors
import shlex
import signal
import socket
import subprocess
import sys
import tempfile
import time
import traceback
from collections.abc import Callable, Mapping
from dataclasses import dataclass, replace
from typing import IO

# the most read from one descriptor in one turn, so that output delays no timer
CHUNK = 4096
# the most chunks read from what an ended child left
DRAIN = 32
# the most kept of an unfinished line; longer than any line looked for
LINE_START = 80

MANAGING = b"orrery: managing "
COMPLETE = b"orrery: startup-complete"
HELLO = b"hello"
EXHAUST = b"exhaust"

# The exit status of a session that failed, an unhandled error included. Not 1, which SDDM
# takes for a failed login: it then leaves a black screen in place of its greeter.
FAILED = 2

STOP_SIGNALS = (signal.SIGTERM, signal.SIGHUP, signal.SIGINT)
DESKTOP = {"XDG_CURRENT_DESKTOP": "orrery:river", "XDG_SESSION_TYPE": "wayland"}
# what programs started by D-Bus or the user manager need to reach the session
PUBLISHED = (
  "WAYLAND_DISPLAY",
  "DISPLAY",
  "XDG_CURRENT_DESKTOP",
  "XDG_SESSION_TYPE",
  "ORRERY_SOCKET",
)
DBUS = "dbus-update-activation-environment"
# the pairs a launcher saves a variable in before it changes it, as
# src/session/client-environment.lisp defines them
HAD, OLD = "ORRERY_HAD_", "ORRERY_OLD_"


@dataclass(frozen=True)
class Timings:
  """Seconds, but for LIMIT, a number of failures."""

  poll: float = 0.1
  grace: float = 2  # from TERM to KILL
  reap: float = 2  # from KILL to giving up
  hello: float = 30
  readiness: float = 30
  delays: tuple[float, float] = (1, 5)  # before a retry, after one failure and after two
  window: float = 30
  limit: int = 3
  publish: float = 2  # for each program that publishes or clears


SHIPPED = Timings()


@dataclass(frozen=True)
class History:
  """The failures that decide what follows the next one."""

  failures: tuple[float, ...] = ()  # their times
  unready: int = 0  # how many in a row never reached managing


def managing(history: History) -> History:
  return replace(history, unready=0)


def after_failure(
  history: History, now: float, ready: bool, timings: Timings
) -> tuple[History, float | None]:
  """HISTORY with a failure at NOW of a child that was READY or not, and the delay
  before the next start: None to end the session."""
  recent = (*(at for at in history.failures if now - at <= timings.window), now)
  unready = 0 if ready else history.unready + 1
  count = max(len(recent), unready)
  delay = None if count >= timings.limit else timings.delays[count - 1]
  return History(recent, unready), delay


def whole_lines(start: bytes, chunk: bytes) -> tuple[list[bytes], bytes]:
  """The lines CHUNK completes after START, and the start of the unfinished one."""
  *lines, rest = (start + chunk).split(b"\n")
  return lines, rest[:LINE_START]


def read_chunk(descriptor: int) -> bytes | None:
  """One chunk from a nonblocking DESCRIPTOR: b"" at its end, None when there is
  nothing yet."""
  try:
    return os.read(descriptor, CHUNK)
  except BlockingIOError:
    return None
  except OSError:
    return b""


def described(status: int) -> str:
  return f"status {status}" if status >= 0 else f"signal {signal.Signals(-status).name}"


def session_environment(environment: Mapping[str, str]) -> dict[str, str]:
  """ENVIRONMENT with the control socket's path, as bin/orrery finds it when
  ORRERY_SOCKET is empty or absent."""
  result = dict(environment)
  runtime, display = result.get("XDG_RUNTIME_DIR"), result.get("WAYLAND_DISPLAY")
  if not result.get("ORRERY_SOCKET") and runtime and display:
    result["ORRERY_SOCKET"] = os.path.join(runtime, f"orrery-{display}.sock")
  return result


def client_environment(environment: Mapping[str, str]) -> dict[str, str]:
  """What ENVIRONMENT held before a launcher changed it: every saved variable as
  it was, and no private pair."""
  client = {name: value for name, value in environment.items() if not name.startswith((HAD, OLD))}
  for name, had in environment.items():
    if name.startswith(HAD):
      saved = name.removeprefix(HAD)
      if had == "1":
        client[saved] = environment.get(OLD + saved, "")
      else:
        client.pop(saved, None)
  return client


def xdg_path(variable: str, default: str, *names: str) -> str:
  base = os.environ.get(variable) or os.path.join(os.path.expanduser("~"), default)
  return os.path.join(base, "orrery", *names)


class Log:
  """The session log, or stderr when it cannot be opened. A failed write is
  ignored: the session matters more."""

  def __init__(self) -> None:
    path = xdg_path("XDG_STATE_HOME", ".local/state", "session.log")
    try:
      os.makedirs(os.path.dirname(path), exist_ok=True)
      self.file = open(path, "ab", buffering=0)  # noqa: SIM115
    except OSError as error:
      self.file = sys.stderr.buffer
      self.say(f"cannot open the log: {error}")

  def write(self, data: bytes) -> None:
    with contextlib.suppress(OSError):
      self.file.write(data)
      self.file.flush()

  def say(self, text: str) -> None:
    self.write(f"{time.strftime('%F %T')} orrery-session: {text}\n".encode())


class Child:
  """A process this one started, and its bounded stop: TERM, then KILL, then
  giving up. Nothing here waits."""

  def __init__(self, role: str, process: subprocess.Popen[bytes], log: Log, timings: Timings):
    self.role, self.process, self.log, self.timings = role, process, log, timings
    self.kill_at: float | None = None
    self.give_up_at: float | None = None

  @property
  def stopping(self) -> bool:
    return self.kill_at is not None

  def stop(self, now: float) -> None:
    if not self.stopping:
      self.kill_at = now + self.timings.grace
      self.process.terminate()

  def poll(self, now: float) -> int | None:
    """The exit status, once reaped. Kill when the grace has passed."""
    status = self.process.poll()
    overdue = self.kill_at is not None and now >= self.kill_at
    if status is None and overdue and self.give_up_at is None:
      self.log.say(f"killing {self.role} (pid {self.process.pid}): it ignored TERM")
      self.process.kill()
      self.give_up_at = now + self.timings.reap
    return status

  def stuck(self, now: float) -> bool:
    return self.give_up_at is not None and now >= self.give_up_at


class Stream:
  """A socket or pipe, read a chunk at a time without blocking. TAKE is given
  each chunk and the lines it completes."""

  def __init__(
    self,
    loop: "Loop",
    source: IO[bytes] | socket.socket,
    take: Callable[[bytes, list[bytes]], None],
  ):
    os.set_blocking(source.fileno(), False)
    self.loop, self.source, self.take = loop, source, take
    self.partial = b""
    self.open = True
    loop.watch(source, self.read)

  def read(self) -> bool:
    """Whether there was anything to read."""
    chunk = read_chunk(self.source.fileno()) if self.open else None
    if chunk:
      lines, self.partial = whole_lines(self.partial, chunk)
      self.take(chunk, lines)
    elif chunk is not None:
      self.close()
    return bool(chunk)

  def drain(self) -> None:
    """Read what is there, without waiting for the end: another process may hold
    a pipe open. Bounded, in case one writes on."""
    for _ in range(DRAIN):
      if not self.read():
        return

  def close(self) -> None:
    if self.open:
      self.open = False
      self.loop.selector.unregister(self.source)
      self.source.close()


class Loop:
  """What both modes do in turn: read what is ready, then step. TERM, HUP and INT
  set one flag; a child's end wakes the loop."""

  def __init__(self, log: Log, timings: Timings):
    self.log, self.timings = log, timings
    self.selector = selectors.DefaultSelector()
    self.stop_requested = False
    wakeup, written = os.pipe2(os.O_NONBLOCK | os.O_CLOEXEC)
    signal.set_wakeup_fd(written, warn_on_full_buffer=False)
    for number in STOP_SIGNALS:
      signal.signal(number, self.request_stop)
    signal.signal(signal.SIGCHLD, lambda *_: None)
    self.watch(wakeup, lambda: read_chunk(wakeup))

  def request_stop(self, *_: object) -> None:
    self.stop_requested = True

  def watch(self, source: IO[bytes] | socket.socket | int, read: Callable[[], object]) -> None:
    self.selector.register(source, selectors.EVENT_READ, read)

  def start(
    self,
    role: str,
    command: list[str],
    environment: Mapping[str, str],
    stderr: IO[bytes] | int,
    stdin: int | None = None,
  ) -> Child | None:
    """A child whose stdout goes to the log."""
    try:
      process = subprocess.Popen(
        command, env=environment, stdin=stdin, stdout=self.log.file, stderr=stderr
      )
    except OSError as error:
      self.log.say(f"cannot start {role}: {error}")
      return None
    self.log.say(f"started {role} (pid {process.pid})")
    return Child(role, process, self.log, self.timings)

  def gone(self, child: Child, now: float) -> bool:
    """Whether CHILD is done with: reaped, or given up on, which abandons the
    session."""
    if child.poll(now) is not None:
      return True
    if child.stuck(now):
      self.log.say(
        f"{child.role} (pid {child.process.pid}) cannot be reaped; abandoning the session"
      )
      self.abandon()
      return True
    return False

  def run(self) -> int:
    while True:
      now = time.monotonic()
      status = self.step(now)
      if status is not None:
        return status
      for key, _ in self.selector.select(self.timings.poll):
        key.data()

  def step(self, now: float) -> int | None:
    """Act on what has happened by NOW; the exit status, when there is one."""
    raise NotImplementedError

  def abandon(self) -> None:
    raise NotImplementedError


class Outer(Loop):
  """Runs River once, and ends it when the session cannot go on."""

  def __init__(self, log: Log, timings: Timings, listener: socket.socket, command: str):
    super().__init__(log, timings)
    self.listener = listener
    self.channel: Stream | None = None
    self.heard: set[bytes] = set()  # the supervisor's lines
    self.failed = False
    self.hello_by = time.monotonic() + timings.hello
    self.watch(listener, self.accept)
    self.river = self.start(
      "river", ["river", "-c", command], {**os.environ, **DESKTOP}, stderr=log.file
    )

  def accept(self) -> None:
    connection, _ = self.listener.accept()
    path = self.listener.getsockname()
    self.selector.unregister(self.listener)
    self.listener.close()
    os.unlink(path)
    self.channel = Stream(self, connection, lambda _, lines: self.heard.update(lines))

  def stop_river(self, now: float, reason: str) -> None:
    if self.river and not self.river.stopping:
      self.log.say(f"ending river: {reason}")
      self.river.stop(now)

  def step(self, now: float) -> int | None:
    if not self.river:
      return FAILED
    if EXHAUST in self.heard:
      self.failed = True
      self.stop_river(now, "orrery failed too often")
    if self.stop_requested:
      self.stop_river(now, "told to stop")
    elif self.channel and not self.channel.open:
      self.stop_river(now, "lost the supervisor")
    elif HELLO not in self.heard and now >= self.hello_by:
      self.failed = True
      self.stop_river(now, f"no hello within {self.timings.hello:g} s")
    if not self.gone(self.river, now):
      return None
    if self.channel:
      self.channel.close()
    status = self.river.process.returncode
    if status is not None:
      self.log.say(f"river ended with {described(status)}")
    return FAILED if self.failed or status != 0 else 0

  def abandon(self) -> None:
    self.failed = True


class Manager(Child):
  """Orrery, and what its two lines have said."""

  def __init__(self, child: Child):
    super().__init__(child.role, child.process, child.log, child.timings)
    self.ready = self.complete = False
    self.ready_by = time.monotonic() + child.timings.readiness


class Supervisor(Loop):
  """Publishes the session, then runs orrery, again after it ends, and its ready
  hook, until told to shut down or orrery has failed too often."""

  def __init__(self, log: Log, timings: Timings, connection: socket.socket, command: str):
    super().__init__(log, timings)
    self.command = command
    self.environment = session_environment(os.environ)
    self.published = [name for name in PUBLISHED if name in self.environment]
    self.connection = connection
    self.channel = Stream(self, connection, lambda *_: None)  # only its end matters
    self.say(HELLO)
    self.status: int | None = None  # set once the session is ending
    self.history = History()
    self.manager: Manager | None = None
    self.stderr: Stream | None = None  # the manager's
    self.next_start: float = 0
    self.hook: Child | None = None
    self.hook_due = False

  def run(self) -> int:
    self.publish()
    try:
      return super().run()
    finally:
      self.clear()

  def helper(self, *command: str, read: bool = False) -> str | None:
    """Run one of the session's programs to its end: what it printed when READ,
    else "". None when it failed, which is logged and changes nothing else."""
    try:
      done = subprocess.run(
        command,
        env=self.environment,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE if read else self.log.file,
        stderr=self.log.file,
        timeout=self.timings.publish,
        check=True,
      )
    except (OSError, subprocess.SubprocessError) as error:
      self.log.say(f"{command[0]} failed: {error}")
      return None
    return done.stdout.decode(errors="replace") if read else ""

  def user_manager(self) -> list[str] | None:
    """The user manager's variables, or None when there is no user manager."""
    shown = self.helper("systemctl", "--user", "show-environment", read=True)
    return None if shown is None else shown.splitlines()

  def publish(self) -> None:
    systemd = [] if self.user_manager() is None else ["--systemd"]
    self.helper(DBUS, *systemd, *self.published)

  def clear(self) -> None:
    """Take back what was published, unless another session has published since.
    D-Bus has no unset, so there the values are emptied, and first, since a broker
    passes them on to the user manager."""
    # River's TERM to its init's group may come now: this and the programs it
    # starts, which inherit this, are to finish
    for number in STOP_SIGNALS:
      signal.signal(number, signal.SIG_IGN)
    variables = self.user_manager()
    ours = f"WAYLAND_DISPLAY={self.environment.get('WAYLAND_DISPLAY')}"
    if any(line.startswith("WAYLAND_DISPLAY=") and line != ours for line in variables or []):
      self.log.say("another session has published since; leaving its variables")
      return
    self.helper(DBUS, *(f"{name}=" for name in self.published))
    if variables is not None:
      self.helper("systemctl", "--user", "unset-environment", *self.published)

  def say(self, line: bytes) -> None:
    with contextlib.suppress(OSError):
      self.connection.sendall(line + b"\n")

  def end(self, status: int, reason: str) -> None:
    """Start nothing more, and stop what runs."""
    if self.status is None:
      self.status = status
      self.log.say(reason)
    for child in (self.manager, self.hook):
      if child:
        child.stop(time.monotonic())

  def shutting_down(self) -> bool:
    """Look at the connection and the flag, and say whether the session is ending."""
    self.channel.drain()
    if self.stop_requested or not self.channel.open:
      self.end(0, "shutting down")
    return self.status is not None

  def abandon(self) -> None:
    self.status = FAILED
    self.channel.close()
    self.end(FAILED, "abandoned")

  def start_manager(self, now: float) -> None:
    child = self.start(
      "manager",
      [self.command],
      self.environment,
      stderr=subprocess.PIPE,
      stdin=subprocess.DEVNULL,
    )
    if child:
      self.manager = Manager(child)
      assert child.process.stderr
      self.stderr = Stream(self, child.process.stderr, self.hear_manager)
    else:
      self.count_failure(now, ready=False)

  def hear_manager(self, chunk: bytes, lines: list[bytes]) -> None:
    """Copy the manager's stderr to the log, and act on its lines."""
    self.log.write(chunk)
    for line in lines:
      if not self.manager or self.manager.stopping:
        return
      if line.startswith(MANAGING):
        self.manager.ready = True
        self.history = managing(self.history)
        self.hook_due = True
      elif line == COMPLETE:
        self.manager.complete = True

  def manager_ended(self, manager: Manager, now: float) -> None:
    if self.stderr:
      self.stderr.drain()
      self.stderr.close()
    self.manager, self.hook_due = None, False
    status = manager.process.returncode
    if self.shutting_down() or status is None:
      return
    if status == 0 and manager.ready and manager.complete:
      self.log.say("orrery ended cleanly; next start in 0 s")
      self.next_start = now
    else:
      stage = "after" if manager.ready else "before"
      self.log.say(f"orrery ended with {described(status)} {stage} managing")
      self.count_failure(now, manager.ready)

  def count_failure(self, now: float, ready: bool) -> None:
    self.history, delay = after_failure(self.history, now, ready, self.timings)
    if delay is None:
      self.end(FAILED, "orrery failed too often; ending the session")
      self.say(EXHAUST)
      self.channel.close()
    else:
      self.log.say(f"next start in {delay:g} s")
      self.next_start = now + delay

  def start_hook(self) -> None:
    self.hook_due = False
    hook = xdg_path("XDG_CONFIG_HOME", ".config", "ready")
    if not os.path.exists(hook):
      self.log.say(f"no ready hook at {hook}")
      return
    self.hook = self.start(
      "hook",
      [hook],
      client_environment(self.environment),
      stderr=self.log.file,
      stdin=subprocess.DEVNULL,
    )

  def step(self, now: float) -> int | None:
    self.shutting_down()
    if self.manager and self.gone(self.manager, now):
      self.manager_ended(self.manager, now)
    hook = self.hook
    if hook and self.gone(hook, now):
      self.hook = None
      if not hook.stopping and hook.process.returncode:
        self.log.say(f"the hook ended with {described(hook.process.returncode)}")
    manager = self.manager
    if manager and not manager.ready and not manager.stopping and now >= manager.ready_by:
      self.log.say(f"orrery is not managing after {self.timings.readiness:g} s; stopping it")
      manager.stop(now)
    if self.hook_due and self.manager and not self.manager.stopping:
      if self.hook:
        self.hook.stop(now)
      elif not self.shutting_down():
        self.start_hook()
    if not self.manager and now >= self.next_start and not self.shutting_down():
      self.start_manager(now)
    if self.status is not None and not self.manager and not self.hook:
      return self.status
    return None


def launch(log: Log, timings: Timings, launcher: str, manager: str) -> int:
  """The outer mode: a private socket, and River running the supervisor."""
  runtime = os.environ.get("XDG_RUNTIME_DIR")
  if not runtime:
    log.say("XDG_RUNTIME_DIR is not set")
    return FAILED
  with tempfile.TemporaryDirectory(prefix="orrery-session-", dir=runtime) as directory:
    path = os.path.join(directory, "supervisor")
    with socket.socket(socket.AF_UNIX) as listener:
      listener.bind(path)
      listener.listen(1)
      command = "exec " + shlex.join([launcher, "--manager", manager, "--supervise", path])
      outer = Outer(log, timings, listener, command)
      try:
        return outer.run()
      finally:
        # an error here must not leave River holding the seat
        if outer.river:
          outer.river.process.terminate()


def supervise(log: Log, timings: Timings, path: str, manager: str) -> int:
  connection = socket.socket(socket.AF_UNIX)
  try:
    connection.connect(path)
  except OSError as error:
    log.say(f"cannot connect to the launcher: {error}")
    return FAILED
  return Supervisor(log, timings, connection, manager).run()


def main(timings: Timings = SHIPPED) -> int:
  launcher = os.path.abspath(sys.argv[0])
  parser = argparse.ArgumentParser(prog="orrery-session", description="An orrery login session.")
  parser.add_argument(
    "--manager", metavar="PROGRAM", default=os.path.join(os.path.dirname(launcher), "orrery-wm")
  )
  parser.add_argument("--supervise", metavar="SOCKET", help="run as River's init")
  arguments = parser.parse_args()
  log = Log()
  try:
    if arguments.supervise:
      return supervise(log, timings, arguments.supervise, arguments.manager)
    return launch(log, timings, launcher, arguments.manager)
  except Exception:
    traceback.print_exc()
    return FAILED


if __name__ == "__main__":
  sys.exit(main())
