"""What the packaging tests share (SL-057)."""

import os
import subprocess
import tempfile
import unittest
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[2]

# On a test that builds a release: it needs the real libraries and SBCL.
needs_a_build = unittest.skipIf(
  os.environ.get("PACKAGING_TESTS") == "quick", "PACKAGING_TESTS=quick"
)


def temporary_directory(test: type[unittest.TestCase] | unittest.TestCase) -> Path:
  """A directory that lasts as long as TEST, a test or a whole class."""
  temporary = tempfile.TemporaryDirectory()
  cleanup = test.addClassCleanup if isinstance(test, type) else test.addCleanup
  cleanup(temporary.cleanup)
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
