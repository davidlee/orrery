#!/usr/bin/env python3
"""compare_packages FIRST SECOND: fail unless two installed prefixes hold the
same files, and the session entry of each runs its own launcher (SL-057)."""

import argparse
import sys
from pathlib import Path

ENTRY = "share/wayland-sessions/orrery.desktop"
LAUNCHER = "bin/orrery-session"

# The files that one package alone may hold. Exact paths, so that no new file
# can hide here. Nix's wrapProgram keeps the program it wraps beside the wrapper.
STATED = frozenset(
  {
    "bin/.orrery-wm-wrapped",
    "bin/.orrery-session-wrapped",
    "bin/.orrery-wrapped",
    "bin/.orrery-project-files-wrapped",
    "share/orrery/noctalia/picker/.preview-wrapped",
    "share/orrery/noctalia/keys/.follow-wrapped",
  }
)


def installed(prefix: Path) -> set[str]:
  """The files below PREFIX, relative to it."""
  return {
    path.relative_to(prefix).as_posix()
    for path in prefix.rglob("*")
    if path.is_symlink() or not path.is_dir()
  }


def only_in(these: set[str], others: set[str]) -> list[str]:
  return sorted(these - others - STATED)


def entry_fault(entry: str, names: set[str]) -> str | None:
  """What is wrong with the session entry ENTRY of a prefix holding NAMES. Its
  Exec is the prefix, which may not be where the files are now, and LAUNCHER."""
  programs = [line.removeprefix("Exec=") for line in entry.splitlines() if line.startswith("Exec=")]
  if len(programs) != 1:
    return "does not have one Exec"
  [program] = programs
  if not (program.startswith("/") and program.endswith(f"/{LAUNCHER}")):
    return f"Exec is not PREFIX/{LAUNCHER}: {program}"
  if LAUNCHER not in names:
    return f"Exec names {LAUNCHER}, which is not installed"
  return None


def faults(first: Path, second: Path) -> list[str]:
  """Why the two prefixes are not the same package, a line for each reason."""
  names = {prefix: installed(prefix) for prefix in (first, second)}
  found = [f"only in {first}: {name}" for name in only_in(names[first], names[second])]
  found += [f"only in {second}: {name}" for name in only_in(names[second], names[first])]
  for prefix, held in names.items():
    fault = entry_fault((prefix / ENTRY).read_text(), held) if ENTRY in held else "is not installed"
    if fault:
      found.append(f"{prefix}: {ENTRY} {fault}")
  return found


def main() -> int:
  parser = argparse.ArgumentParser(description=__doc__)
  parser.add_argument("first", type=Path, help="an installed prefix")
  parser.add_argument("second", type=Path, help="another")
  options = parser.parse_args()
  found = faults(options.first, options.second)
  for line in found:
    print(line)
  return 1 if found else 0


if __name__ == "__main__":
  sys.exit(main())
