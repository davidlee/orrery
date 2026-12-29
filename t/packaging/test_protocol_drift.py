"""The drift check, run as a program on temporary copies of protocols/ (SL-057).

The environment's root is made from the same files, so no test depends on the
development shell."""

import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from xml.etree import ElementTree

REPOSITORY = Path(__file__).resolve().parents[2]
SCRIPT = REPOSITORY / "scripts" / "protocol_drift.py"

CHANGED = "stable/river-workspace-v1.xml"
MISSING = "staging/ext-idle-notify/ext-idle-notify-v1.xml"
UNKNOWN = "stable/viewporter/viewporter.xml"


def change(file: Path) -> None:
  """Change FILE so that it still parses."""
  file.write_bytes(file.read_bytes() + b"<!-- changed -->\n")
  ElementTree.parse(file)


class ProtocolDrift(unittest.TestCase):
  def setUp(self) -> None:
    temporary = tempfile.TemporaryDirectory()
    self.addCleanup(temporary.cleanup)
    self.root = Path(temporary.name)
    self.protocols = self.copy_protocols("protocols")
    self.environment = self.copy_protocols("environment")

  def copy_protocols(self, name: str) -> Path:
    return shutil.copytree(REPOSITORY / "protocols", self.root / name)

  def check(self, *roots: Path, variable: str | None = None) -> subprocess.CompletedProcess[str]:
    """Run the program against ROOTS, or against VARIABLE as it stands."""
    environ = dict(os.environ)
    if variable is None:
      variable = os.pathsep.join(map(str, roots or (self.environment,)))
    environ["WAYLAND_PROTOCOL_DIRS"] = variable
    return subprocess.run(
      [sys.executable, str(SCRIPT), str(self.protocols)],
      check=False,
      env=environ,
      capture_output=True,
      text=True,
    )

  def faults(self, result: subprocess.CompletedProcess[str]) -> dict[str, str]:
    """The fault of each file a failed run named."""
    self.assertEqual(result.returncode, 1, result.stderr)
    lines = result.stderr.splitlines()
    faults = dict(line.split(": ", 1) for line in lines)
    self.assertEqual(len(faults), len(lines), result.stderr)
    return faults

  def test_equal_copies_pass(self) -> None:
    result = self.check()
    self.assertEqual(result.returncode, 0, result.stderr)
    self.assertEqual(result.stderr, "")

  def test_a_changed_protocol_is_named(self) -> None:
    change(self.protocols / CHANGED)
    faults = self.faults(self.check())
    self.assertEqual(list(faults), [CHANGED])
    self.assertIn("differs", faults[CHANGED])
    self.assertIn(str(self.environment / CHANGED), faults[CHANGED])

  def test_a_missing_protocol_is_named(self) -> None:
    (self.protocols / MISSING).unlink()
    faults = self.faults(self.check())
    self.assertEqual(list(faults), [MISSING])
    self.assertIn("missing", faults[MISSING])

  def test_every_faulty_file_is_named_and_no_sound_one(self) -> None:
    change(self.protocols / CHANGED)
    change(self.protocols / "wayland.xml")
    (self.protocols / MISSING).unlink()
    (self.environment / UNKNOWN).unlink()
    faults = self.faults(self.check())
    self.assertEqual(set(faults), {CHANGED, "wayland.xml", MISSING, UNKNOWN})
    self.assertIn("differs", faults[CHANGED])
    self.assertIn("differs", faults["wayland.xml"])
    self.assertIn("missing", faults[MISSING])
    self.assertIn("no counterpart", faults[UNKNOWN])

  def test_a_protocol_the_environment_lacks_is_named(self) -> None:
    extra = "stable/extra-v1.xml"
    (self.protocols / extra).write_text("<protocol name='extra'/>\n")
    faults = self.faults(self.check())
    self.assertEqual(list(faults), [extra])
    self.assertIn("no counterpart", faults[extra])

  def test_the_first_root_with_a_file_is_compared(self) -> None:
    later = self.copy_protocols("later")
    change(later / CHANGED)
    self.assertEqual(self.check(self.environment, later).returncode, 0)
    self.assertEqual(list(self.faults(self.check(later, self.environment))), [CHANGED])

  def test_an_environment_with_no_protocol_directory_fails(self) -> None:
    for variable in ("", str(self.root / "absent"), os.pathsep):
      with self.subTest(variable=variable):
        result = self.check(variable=variable)
        self.assertEqual(result.returncode, 1)
        self.assertIn("WAYLAND_PROTOCOL_DIRS names no directory", result.stderr)


if __name__ == "__main__":
  unittest.main()
