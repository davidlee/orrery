#!/usr/bin/env python3
"""Compare the pinned protocols in protocols/ with the development shell's,
byte for byte, and name every file at fault (SL-057)."""

import argparse
import os
import sys
from pathlib import Path

VARIABLE = "WAYLAND_PROTOCOL_DIRS"
REPOSITORY_PROTOCOLS = Path(__file__).resolve().parent.parent / "protocols"

# The protocols system orrery is built from.
EXPECTED = (
  "wayland.xml",
  "stable/river-activation-v1.xml",
  "stable/river-axis-bindings-v1.xml",
  "stable/river-layer-shell-v1.xml",
  "stable/river-window-management-v1.xml",
  "stable/river-workspace-v1.xml",
  "stable/river-xkb-bindings-v1.xml",
  "stable/viewporter/viewporter.xml",
  "staging/ext-idle-notify/ext-idle-notify-v1.xml",
  "staging/single-pixel-buffer/single-pixel-buffer-v1.xml",
)


def environment_roots(value: str) -> list[Path]:
  """The existing directories VALUE names, in lookup order."""
  return [Path(entry) for entry in value.split(os.pathsep) if entry and Path(entry).is_dir()]


def protocol_names(protocols: Path) -> list[str]:
  """The expected files, then any other XML file below PROTOCOLS."""
  found = sorted(file.relative_to(protocols).as_posix() for file in protocols.rglob("*.xml"))
  return list(dict.fromkeys([*EXPECTED, *found]))


def fault(name: str, protocols: Path, roots: list[Path]) -> str | None:
  """What is wrong with the pinned file NAME, or None."""
  pinned = protocols / name
  if not pinned.is_file():
    return f"missing from {protocols}"
  # The bindings generator takes the first root that has the file.
  original = next((root / name for root in roots if (root / name).is_file()), None)
  if original is None:
    return f"no counterpart below ${VARIABLE}"
  if pinned.read_bytes() != original.read_bytes():
    return f"differs from {original}"
  return None


def main() -> int:
  parser = argparse.ArgumentParser(description=__doc__)
  parser.add_argument("protocols", nargs="?", type=Path, default=REPOSITORY_PROTOCOLS)
  protocols: Path = parser.parse_args().protocols
  roots = environment_roots(os.environ.get(VARIABLE, ""))
  if not roots:
    print(f"{VARIABLE} names no directory: run this in the development shell", file=sys.stderr)
    return 1
  faults = [
    f"{name}: {found}"
    for name in protocol_names(protocols)
    if (found := fault(name, protocols, roots))
  ]
  for line in faults:
    print(line, file=sys.stderr)
  return 1 if faults else 0


if __name__ == "__main__":
  sys.exit(main())
