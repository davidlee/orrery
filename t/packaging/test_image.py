"""The saved executable (SL-057): what it is built by and what it does.

Each probe takes the installed executable of ORRERY_IMAGE, or builds one from
this checkout's archive, and runs it in a sandbox."""

import json
import os
import re
import shutil
import socket
import time
import unittest
from collections.abc import Callable
from pathlib import Path
from typing import Any

from support import (
  REPOSITORY,
  RiverSession,
  Sandbox,
  eventually,
  installation,
  needs_a_build,
  run,
  temporary_directory,
  write,
)

BUILD_IMAGE = REPOSITORY / "packaging" / "build-image"
CHECK_IMAGE = REPOSITORY / "packaging" / "check-image"

LIBRARIES = ("libwayland-client", "libxkbcommon", "libcairo")

CLIENT = "com.andrewsoutar.cl-wayland-client"
PROTOCOLS = f"{CLIENT}.protocol/stable"
# A function of each layer of the image, and the file that defines it.
DEFINITIONS = {
  "orrery.model::rect-union": "src/model/geometry.lisp",
  "orrery.wm::wm-image": "src/wm/scope.lisp",
  "orrery.session:run-session": "src/session/main.lisp",
  "orrery.commands::focused-window": "src/commands/commands.lisp",
  "orrery.projects:declarations-file": "projects/reload.lisp",
  f"{CLIENT}/core:rebuild-interfaces": "vendor/cl-wayland-client/core.lisp",
  "com.inuoe.jzon:parse": "lib/jzon/src/jzon.lisp",
  f"{PROTOCOLS}/river-window-management-v1::river-window-manager-v1-manage-finish": (
    "vendor/cl-wayland-client/generated/stable/river-window-management-v1/generated.lisp"
  ),
  "orrery-image:start": "packaging/image.lisp",
}

# An init.lisp that writes where each of DEFINITIONS says it is defined, then
# every file that any definition in the whole heap names.
REPORT = """
(with-open-file (out (merge-pathnames "definitions" (user-homedir-pathname))
                     :direction :output)
  (dolist (name '(%s))
    (format out "DEFINED ~a~%%"
            (sb-introspect:definition-source-pathname
             (sb-introspect:find-definition-source (fdefinition name)))))
  (let ((names (make-hash-table :test 'equal)))
    ;; Twice: one walk of the heap can miss objects.
    (loop repeat 2
          do (sb-ext:gc :full t)
             (sb-vm:map-allocated-objects
              (lambda (object type size)
                (declare (ignore type size))
                (typecase object
                  (sb-c::debug-source
                   (setf (gethash (sb-c::debug-source-namestring object) names) t))
                  (sb-c::definition-source-location
                   (setf (gethash (sb-c::definition-source-location-namestring object)
                                  names)
                         t))))
              :all))
    (loop for name being the hash-keys of names
          when name do (format out "NAMED ~a~%%" name))))
"""


# What orrery and its clients run, and the CLI's own tools.
SESSION_TOOLS = ("river", "foot", "env", "jq", "socat", "timeout", "sh", "mv", "ls")

# An init.lisp for UsersHome: each section notes what it found, or what stopped
# it, and all is written as JSON before startup is complete.
USERS_INIT = """
(defparameter *report* (make-hash-table :test 'equal))

(defun note (key value)
  (setf (gethash key *report*) value))

(defmacro section (name &body body)
  `(handler-case (progn ,@body)
     (error (condition) (note ,name (format nil "~a" condition)))))

(defun words (variable)
  "What bundled code makes of VARIABLE, saved as absent, through SAVED-NAME."
  (coerce (orrery.session::client-environment-words (list (format nil "~a=0" variable)))
          'vector))

(orrery:spawn (list "sh" "-c" "cd && env -0 >env.tmp && mv env.tmp env"))

(section "user system"
  (asdf:load-system "greeting")
  (note "greeting" (uiop:symbol-call :greeting :hello))
  (note "fasl" (uiop:native-namestring
                (truename (first (asdf:output-files
                                  'asdf:compile-op
                                  (asdf:find-component "greeting" "greeting")))))))

(section "newer library"
  (note "refused" (handler-case (progn (asdf:load-system "wants-newer") "loaded")
                    (asdf:missing-dependency-of-version (condition)
                      (princ-to-string condition))))
  (asdf:load-system "wants-any")
  (note "flatten" (coerce (uiop:symbol-call :alexandria :flatten '((1) (2))) 'vector))
  (note "alexandria" (asdf:component-version (asdf:find-system "alexandria")))
  (note "asdf" (asdf:asdf-version)))

(section "live changes"
  (note "before" (vector (words "PATCHED_HAD_X") (words "LOADED_HAD_X")))
  ;; Only the first start is patched.
  (unless (probe-file "patched")
    (with-open-file (out "patched" :direction :output))
    (defun orrery.session::saved-name (variable)
      (and (uiop:string-prefix-p "PATCHED_HAD_" variable) "Y"))
    (note "redefined" (words "PATCHED_HAD_X"))
    (load (merge-pathnames "patch.lisp" (user-homedir-pathname)))
    (note "loaded" (words "LOADED_HAD_X"))))

(with-open-file (out "report.tmp" :direction :output :if-exists :supersede)
  (com.inuoe.jzon:stringify *report* :stream out))
(rename-file "report.tmp" "report.json")
"""

PATCH = """
(in-package #:orrery.session)
(defun saved-name (variable)
  (and (uiop:string-prefix-p "LOADED_HAD_" variable) "Z"))
"""

# The runtime's sizes as this process has them, and a random number.
SIZES_INIT = """
(with-open-file (out "report.json" :direction :output)
  (com.inuoe.jzon:stringify
   (vector (sb-ext:dynamic-space-size)
           ;; 32 bits wide in SBCL 2.6.11, 64 in 2.6.9: the low half holds it.
           (sb-alien:extern-alien "thread_control_stack_size" (sb-alien:unsigned 32))
           (sb-ext:bytes-consed-between-gcs)
           (random (expt 2 62)))
   :stream out))
"""

# ASDF's first use here has it read its registry again, by the settings it keeps.
RESCAN_INIT = """
(asdf:initialize-source-registry)
(asdf:load-system "greeting")
(format *error-output* "~&~a from a user's system~%" (uiop:symbol-call :greeting :hello))
"""

# Says whether sb-sprof, which the image does not bundle, is there before and
# after it is required.
MODULE_INIT = """
(flet ((say (when)
         (format *error-output* "~&sb-sprof ~a: ~a~%" when (and (find-package :sb-sprof) t))))
  (say "before")
  (require :sb-sprof)
  (say "after"))
"""

# A newer copy of a bundled system NAME, which says if it is ever loaded.
FAKE_SYSTEM = """(defsystem "{name}" :version "999.0.0" :components ((:file "fake")))"""
FAKE_FILE = """(with-open-file (out (merge-pathnames "copies-loaded" (user-homedir-pathname))
                     :direction :output :if-exists :append :if-does-not-exist :create)
  (write-line "{name}" out))
"""

# What a launcher leaves: the user's library path, a variable the user had set
# empty and one the user did not have; and a registry of the user's own.
LAUNCHED = {
  "ORRERY_HAD_LD_LIBRARY_PATH": "1",
  "ORRERY_OLD_LD_LIBRARY_PATH": "/opt/one/lib:/opt/two/lib",
  "EMPTIED": "the launcher's",
  "ORRERY_HAD_EMPTIED": "1",
  "ORRERY_OLD_EMPTIED": "",
  "ADDED": "the launcher's",
  "ORRERY_HAD_ADDED": "",
  "CL_SOURCE_REGISTRY": "/opt/lisp//:",
}


def users_systems() -> dict[str, str]:
  """The user's systems, in ASDF's ordinary place under a home."""
  files = {
    "greeting/greeting.asd": '(defsystem "greeting" :components ((:file "greeting")))',
    "greeting/greeting.lisp": """(defpackage #:greeting (:use #:cl))
(in-package #:greeting)
(defun hello () "hello")
""",
    "wants-newer/wants-newer.asd": """(defsystem "wants-newer"
  :depends-on ((:version "alexandria" "999")))""",
    "wants-any/wants-any.asd": '(defsystem "wants-any" :depends-on ("alexandria"))',
  }
  for name in ("alexandria", "asdf"):
    files[f"{name}/{name}.asd"] = FAKE_SYSTEM.format(name=name)
    files[f"{name}/fake.lisp"] = FAKE_FILE.format(name=name)
  return {f"common-lisp/{name}": text for name, text in files.items()}


def free_port() -> int:
  with socket.socket() as probe:
    probe.bind(("127.0.0.1", 0))
    return probe.getsockname()[1]


def slynk_eval(port: int, form: str) -> str:
  """What slynk on PORT answers when asked to evaluate FORM."""
  with socket.create_connection(("127.0.0.1", port), timeout=30) as connection:
    request = f'(:emacs-rex {form} "COMMON-LISP-USER" t 1)'.encode()
    connection.sendall(f"{len(request):06x}".encode() + request)
    with connection.makefile("rb") as said:
      while header := said.read(6):
        message = said.read(int(header, 16)).decode()
        if message.startswith("(:return "):
          return message
  raise AssertionError("slynk closed the connection without an answer")


def offer_slynk(sandbox: Sandbox) -> tuple[int, Path]:
  """Give the home of SANDBOX the user's SLY. Answers a free port for slynk to
  take, and SLY's directory, which the session must see."""
  sly = os.environ.get("ORRERY_TEST_SLY")
  assert sly, "ORRERY_TEST_SLY is not set: name SLY's directory, which holds slynk/slynk.asd"
  share = sandbox.home / ".local" / "share"
  share.mkdir(parents=True)
  (share / "sly").symlink_to(sly)
  return free_port(), Path(sly).resolve()


@needs_a_build
class UsersHome(unittest.TestCase):
  """One session in the home of a user with systems, newer copies of bundled
  ones, a SLY install, a patch, and a launcher's saved variables; then orrery
  quit, and started again."""

  sandbox: Sandbox
  session: RiverSession
  port: int
  first: dict[str, Any]
  second: dict[str, Any]

  @classmethod
  def setUpClass(cls) -> None:
    cls.sandbox = Sandbox(cls, installation(), *SESSION_TOOLS)
    home = cls.sandbox.home
    write(home, users_systems() | {"patch.lisp": PATCH})
    cls.port, sly = offer_slynk(cls.sandbox)
    cls.session = RiverSession(
      cls,
      cls.sandbox,
      USERS_INIT,
      variables=LAUNCHED | {"ORRERY_SLYNK_PORT": str(cls.port)},
      visible=(sly,),
      starts=10,
    )
    report = home / "report.json"
    cls.first = json.loads(report.read_text())
    report.unlink()
    cls.session.orrery("quit")
    cls.session.wait_for("orrery: exit 0")
    # River refuses a new window manager until it has seen the old one go; a
    # start so refused ends at once, and the next is tried.
    cls.session.wait_for("orrery: startup-complete", count=2)
    # A refused start exits 0 too; anything else is a crash.
    if set(cls.session.exits()) != {"0"}:
      raise AssertionError(f"a start failed:\n{cls.session.log()}")
    cls.second = json.loads(report.read_text())

  def found(self, report: dict[str, Any], key: str) -> Any:
    self.assertIn(key, report, f"{report}\n{self.session.log()}")
    return report[key]

  def test_a_user_system_loads_into_the_users_cache(self) -> None:
    self.assertEqual(self.found(self.first, "greeting"), "hello")
    home = self.sandbox.home
    fasl = Path(self.found(self.first, "fasl"))
    self.assertTrue(fasl.is_relative_to(home / ".cache" / "common-lisp"), fasl)
    self.assertTrue(fasl.is_file())
    elsewhere = [
      path for path in self.sandbox.work.rglob("*.fasl") if not path.is_relative_to(home / ".cache")
    ]
    self.assertEqual(elsewhere, [])

  def test_slynk_evaluates_a_form(self) -> None:
    form = '(cl:format nil "~a ~a" (cl:package-name (cl:find-package :orrery)) (cl:+ 40 2))'
    said = self.session.log()
    self.assertEqual(slynk_eval(self.port, form), '(:return (:ok "ORRERY 42") 1)', said)

  def test_a_client_gets_the_users_environment(self) -> None:
    written = self.sandbox.home / "env"
    eventually(written.is_file, "environment from the client")
    entries = written.read_text().split("\0")
    client = dict(entry.split("=", 1) for entry in entries if entry)
    expected = {
      "LD_LIBRARY_PATH": "/opt/one/lib:/opt/two/lib",
      "EMPTIED": "",
      "CL_SOURCE_REGISTRY": "/opt/lisp//:",
    }
    self.assertEqual({name: client.get(name) for name in expected}, expected)
    self.assertNotIn("ADDED", client)
    private = [name for name in client if name.startswith(("ORRERY_HAD_", "ORRERY_OLD_"))]
    self.assertEqual(private, [])
    for name in ("ASDF_OUTPUT_TRANSLATIONS", "XDG_CACHE_HOME", "SBCL_HOME"):
      self.assertNotIn(name, client)
    for directory in self.sandbox.installed.hidden:
      self.assertEqual([v for v in client.values() if str(directory) in v], [])

  def test_a_bundled_function_can_be_redefined(self) -> None:
    original = [[], []]
    self.assertEqual(self.found(self.first, "before"), original)
    for how, name in (("redefined", "Y"), ("loaded", "Z")):
      with self.subTest(how):
        words = self.found(self.first, how)
        self.assertEqual(words[-2:], ["-u", name])
    self.assertEqual(self.found(self.second, "before"), original)

  def test_a_newer_library_in_the_registry_replaces_nothing(self) -> None:
    self.assertIn("999", self.found(self.first, "refused"))
    self.assertEqual(self.found(self.first, "flatten"), [1, 2])
    self.assertNotEqual(self.found(self.first, "alexandria"), "999.0.0")
    self.assertNotEqual(self.found(self.first, "asdf"), "999.0.0")
    copies = self.sandbox.home / "copies-loaded"
    self.assertEqual(copies.read_text() if copies.exists() else "", "")
    # The version error left the bundled definitions open to a patch.
    self.assertEqual(self.found(self.first, "loaded")[-2:], ["-u", "Z"])


@needs_a_build
class Image(unittest.TestCase):
  def test_the_image_manages_windows_in_another_home(self) -> None:
    sandbox = Sandbox(self, installation(), *SESSION_TOOLS)
    home = sandbox.home
    declarations = '(define-project "elsewhere" :root "~/elsewhere")'
    write(home, {".config/projects/projects.lisp": declarations})
    (home / "elsewhere").mkdir()
    self.assertNotEqual(sandbox.run("/bin/sh", "-c", "command -v sbcl").returncode, 0)
    for directory in sandbox.installed.hidden:
      self.assertEqual(sandbox.run("ls", "-A", directory).stdout, "", directory)
    session = RiverSession(self, sandbox, starts=10)

    def terminals() -> list[int]:
      return [window["id"] for window in session.query("windows") if window["app_id"] == "foot"]

    def context_names() -> list[str]:
      return [context["name"] for context in session.query("contexts")]

    self.assertEqual(session.orrery("spawn-terminal").returncode, 0)
    [terminal] = eventually(terminals, "foot window")
    for form in ("json", "toml"):
      export = home / ".cache" / "orrery" / f"projects.{form}"
      eventually(export.is_file, f"{form} export")
      self.assertIn("elsewhere", export.read_text())

    # Only the saved state holds the name for the next process.
    self.assertEqual(session.orrery("rename-context", "kept").returncode, 0)
    eventually(lambda: "kept" in context_names(), "renamed context")
    self.assertEqual(session.orrery("quit").returncode, 0)
    session.wait_for("orrery: exit 0")
    session.wait_for("orrery: startup-complete", count=2)
    self.assertEqual(terminals(), [terminal])
    self.assertIn("kept", context_names())

    before = session.exits()
    self.assertEqual(set(before), {"0"}, session.log())
    session.end_river()
    session.wait_until(lambda: len(session.exits()) > len(before), "end of the image after river's")

  def test_the_saved_runtime_sizes_are_in_force(self) -> None:
    def start() -> list[int]:
      sandbox = Sandbox(self, installation(), *SESSION_TOOLS)
      session = RiverSession(self, sandbox, SIZES_INIT)
      report = sandbox.home / "report.json"
      self.assertTrue(report.is_file(), session.log())
      return json.loads(report.read_text())

    # Two starts alike in all they do, so an unseeded state would repeat itself.
    first, second = start(), start()
    mib = 1024 * 1024
    self.assertEqual(first[:3], [3072 * mib, 2 * mib, 64 * mib])
    self.assertNotEqual(first[3], second[3])

  def test_other_arguments_are_refused(self) -> None:
    sandbox = Sandbox(self, installation())
    result = sandbox.run(sandbox.installed.image, "--bogus")
    self.assertEqual((result.returncode, result.stdout), (2, ""))
    self.assertIn("usage: ", result.stderr)
    # The runtime's own options are not among them.
    sized = ("--dynamic-space-size", "1024", "--end-runtime-options", "--version")
    self.assertEqual(sandbox.run(sandbox.installed.image, *sized).returncode, 0)

  def test_the_builds_registry_is_forgotten(self) -> None:
    sandbox = Sandbox(self, installation(), *SESSION_TOOLS)
    write(sandbox.home, users_systems())
    session = RiverSession(self, sandbox, RESCAN_INIT)
    self.assertIn("hello from a user's system", session.lines)

  def test_a_missing_library_is_reported_and_exits_1(self) -> None:
    sandbox = Sandbox(self, installation())
    image = sandbox.installed.image
    # With every library there it answers, and the loader says where it found each.
    checked = sandbox.run(image, "--version", variables={"LD_DEBUG": "libs"})
    self.assertEqual(checked.returncode, 0, checked.stderr[-4000:])
    self.assertRegex(checked.stdout, r"\Aorrery [0-9.]+\n\Z")
    loaded = re.findall(r"calling init: (\S+)", checked.stderr)
    empty = sandbox.work / "empty"
    empty.touch()
    for library in LIBRARIES:
      with self.subTest(library):
        found = {os.path.realpath(path) for path in loaded if Path(path).name.startswith(library)}
        self.assertEqual(len(found), 1, f"{library} loaded from {found}")
        began = time.monotonic()
        result = sandbox.run(image, covered={found.pop(): empty})
        self.assertLess(time.monotonic() - began, 10)
        self.assertEqual(result.returncode, 1, result.stderr[-4000:])
        said = [line for line in result.stderr.splitlines() if line.startswith("orrery: ")]
        self.assertEqual(len(said), 1, result.stderr[-4000:])
        self.assertIn(library, said[0])

  def test_definitions_name_the_installed_source(self) -> None:
    sandbox = Sandbox(self, installation(), "river")
    session = RiverSession(self, sandbox, REPORT % " ".join(DEFINITIONS))
    report = sandbox.home / "definitions"
    self.assertTrue(report.is_file(), session.log())
    lines = [line.split(" ", 1) for line in report.read_text().splitlines()]
    sources = sandbox.installed.sources
    defined = [path for kind, path in lines if kind == "DEFINED"]
    self.assertEqual(
      dict(zip(DEFINITIONS, defined, strict=True)),
      {name: sources + file for name, file in DEFINITIONS.items()},
    )
    # SBCL's own files have logical names; init.lisp is the user's.
    named = [name for kind, name in lines if kind == "NAMED"]
    self.assertIn(f"{sources}src/model/geometry.lisp", named)
    elsewhere = [
      name
      for name in named
      if name.startswith("/") and not name.startswith((sources, str(sandbox.home)))
    ]
    self.assertEqual(elsewhere, [])
    # What M-. opens is there, but for the generated bindings, which no release
    # holds, and the registry that only the build loads. A definition made as a
    # fasl loads names the fasl: no release holds one, but its source must be.
    tree = sandbox.installed.image.parent.parent / "share" / "orrery" / "src"
    files = {
      re.sub(r"\.fasl$", ".lisp", name.removeprefix(sources))
      for name in named
      if name.startswith(sources)
    }
    absent = [
      file
      for file in sorted(files)
      if not file.startswith("vendor/cl-wayland-client/generated/")
      and file != "packaging/release.lisp"
      and not (tree / file).is_file()
    ]
    self.assertEqual(absent, [])

  @unittest.skipUnless(CHECK_IMAGE.exists(), "no build scripts beside the tests")
  def test_a_stripped_image_is_refused(self) -> None:
    sandbox = Sandbox(self, installation(), "env", "timeout")
    image = sandbox.installed.image
    # What holds the saved heap: not the image when that is a wrapper.
    saved = Path(os.environ.get("ORRERY_IMAGE_WRAPPED") or image)

    def check(executable: Path) -> int:
      return sandbox.run("/bin/sh", CHECK_IMAGE, executable, visible=(CHECK_IMAGE,)).returncode

    def copied(name: str, harm: Callable[[Path], object]) -> Path:
      """A copy of SAVED after HARM, started as the image starts SAVED."""
      copy = Path(shutil.copy(saved, sandbox.work / name))
      copy.chmod(0o755)
      harm(copy)
      if saved == image:
        return copy
      script = image.read_text()
      self.assertIn(str(saved), script)
      wrapper = sandbox.work / f"{name}-wrapper"
      wrapper.write_text(script.replace(str(saved), str(copy)))
      wrapper.chmod(0o755)
      return wrapper

    self.assertEqual(check(image), 0)
    # A refusal below is then the damage's, not the copying's.
    self.assertEqual(check(copied("whole", lambda copy: None)), 0)
    strip = shutil.which("strip")
    assert strip, "strip is not on PATH"
    damage = {
      "stripped": lambda copy: self.assertEqual(run(strip, copy).returncode, 0),
      "truncated": lambda copy: os.truncate(copy, saved.stat().st_size // 2),
    }
    for name, harm in damage.items():
      with self.subTest(name):
        self.assertEqual(check(copied(name, harm)), 1)

  @unittest.skipUnless(
    os.environ.get("ORRERY_IMAGE_MODULES"),
    "ORRERY_IMAGE_MODULES is not set: this package carries no SBCL modules",
  )
  def test_a_module_that_is_not_bundled_can_be_required(self) -> None:
    sandbox = Sandbox(self, installation(), *SESSION_TOOLS)
    session = RiverSession(self, sandbox, MODULE_INIT)
    for line in ("sb-sprof before: NIL", "sb-sprof after: T"):
      self.assertIn(line, session.lines, session.log())


# Stands in for SBCL: notes the fasl cache it was given and writes a file there,
# then does what ENDING says in place of saving an image.
FAKE_SBCL = """#!/bin/sh
printf '%s\\n' "${ASDF_OUTPUT_TRANSLATIONS-unset}" "$XDG_CACHE_HOME" >"$RECORD"
ls -A "$XDG_CACHE_HOME" >>"$RECORD"
: >"$XDG_CACHE_HOME/fasl"
eval "output=\\${$(($# - 1))}"
ENDING
"""
# A bare prompt, which is what a stripped image can be.
SAVES_A_BARE_LISP = """printf '#!/bin/sh\\necho "* "\\n' >"$output"
chmod +x "$output\""""


@unittest.skipUnless(BUILD_IMAGE.exists(), "no build scripts beside the tests")
class BuildScript(unittest.TestCase):
  def test_a_failed_build_leaves_nothing(self) -> None:
    endings = {"an image that fails the check": SAVES_A_BARE_LISP, "a Lisp error": "exit 1"}
    for case, ending in endings.items():
      with self.subTest(case):
        root = temporary_directory(self)
        sbcl, output, record = root / "sbcl", root / "orrery-wm", root / "record"
        sbcl.write_text(FAKE_SBCL.replace("ENDING", ending))
        sbcl.chmod(0o755)
        output.write_text("from an earlier build")
        result = run(
          BUILD_IMAGE,
          output,
          root,
          SBCL=str(sbcl),
          RECORD=str(record),
          ASDF_OUTPUT_TRANSLATIONS="/:/var/empty",
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(output.exists())
        # The cache was the build's own: empty, and gone with it.
        translations, cache, *contents = record.read_text().splitlines()
        self.assertEqual((translations, contents), ("unset", []))
        self.assertFalse(Path(cache).exists())
