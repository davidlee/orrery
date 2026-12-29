"""packaging/archive.py, run as a program (SL-057).

The quick tests give it a small tree whose libraries are tarballs made here, with
file: URLs, and a temporary home. The build tests give it this checkout and
compile the result in a sandbox."""

import hashlib
import io
import os
import shutil
import subprocess
import sys
import tarfile
import unittest
from pathlib import Path

from support import REPOSITORY, needs_a_build, run, temporary_directory

PROGRAM = REPOSITORY / "packaging" / "archive.py"
TOP = "orrery-0.1.0"
# git must see neither the user's settings nor the system's
NO_GIT_CONFIG = {"GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1"}

PATCH = """\
--- a/code.lisp
+++ b/code.lisp
@@ -1 +1 @@
-(original)
+(patched)
"""
FAILING_PATCH = PATCH.replace("(original)", "(absent)")

PROTOCOL = """\
<protocol name="a">
  <copyright>
    Copyright A
      indented
  </copyright>
</protocol>
"""

# Every name the program takes from a tree, with something in each.
TREE = {
  "orrery.asd": '(defsystem "orrery"\n  :version "0.1.0")\n',
  "src/a.lisp": "(a)\n",
  "projects/a.lisp": "(a)\n",
  "vendor/wayland/LICENSE": "wayland's licence\n",
  "vendor/README.md": "vendored\n",
  "protocols/stable/a-v1.xml": PROTOCOL,
  "bin/tool": "#!/bin/sh\n",
  "contrib/a": "a\n",
  "docs/one.md": "the same\n",
  "docs/two.md": "the same\n",
  "README.md": "readme\n",
  "orrery.jpg": "jpg\n",
  "orrery-logo.svg": "svg\n",
  "LICENCE-GPLv3.txt": "GPL\n",
  "scripts/a": "a\n",
  "t/a.lisp": "(a)\n",
}

LIBRARY = {"code.lisp": "(original)\n", "LICENSE": "the library's licence\n"}


def write(root: Path, files: dict[str, str]) -> Path:
  for name, content in files.items():
    (root / name).parent.mkdir(parents=True, exist_ok=True)
    (root / name).write_text(content)
  return root


def tarball(files: dict[str, str]) -> bytes:
  """A library as upstream ships one: FILES below one top directory."""
  buffer = io.BytesIO()
  with tarfile.open(fileobj=buffer, mode="w:gz") as archive:
    for name, content in files.items():
      info = tarfile.TarInfo(f"lib-1.0/{name}")
      info.size = len(content.encode())
      archive.addfile(info, io.BytesIO(content.encode()))
  return buffer.getvalue()


def contents(archive: Path) -> dict[str, str]:
  """The files of ARCHIVE below its top directory."""
  with tarfile.open(archive) as opened:
    found = {}
    for member in opened:
      top, name = member.name.split("/", 1)
      assert top == TOP, member.name
      found[name] = opened.extractfile(member).read().decode()  # type: ignore[union-attr]
    return found


class Preparation(unittest.TestCase):
  def setUp(self) -> None:
    self.root = temporary_directory(self)
    self.tree = write(self.root / "tree", TREE)
    (self.tree / "bin/tool").chmod(0o755)
    self.upstream = self.root / "upstream"
    self.cache = self.root / "cache" / "orrery" / "libraries"
    self.output = self.root / "out.tar"
    self.pin()

  def pin(
    self,
    files: dict[str, str] = LIBRARY,
    *,
    sha256: str | None = None,
    licence_file: str | None = "LICENSE",
    patch: str | None = None,
  ) -> Path:
    """Publish library "lib" made of FILES and pin it in the tree."""
    content = tarball(files)
    published = self.upstream / "lib-1.0.tgz"
    published.parent.mkdir(exist_ok=True)
    published.write_bytes(content)
    # a new library under an old name
    shutil.rmtree(self.cache, ignore_errors=True)
    lines = [
      "[lib]",
      f'url = "{published.as_uri()}"',
      f'sha256 = "{sha256 or hashlib.sha256(content).hexdigest()}"',
    ]
    if licence_file:
      lines.append(f'licence-file = "{licence_file}"')
    if patch:
      write(self.tree, {"packaging/fix.patch": patch})
      lines.append('patches = ["fix.patch"]')
    write(self.tree, {"packaging/libraries.toml": "\n".join(lines) + "\n"})
    return published

  def program(
    self, *arguments: str | Path, program: Path = PROGRAM
  ) -> subprocess.CompletedProcess[str]:
    """Run PROGRAM with ARGUMENTS and a temporary home."""
    return run(
      sys.executable,
      "-B",
      program,
      *arguments,
      HOME=str(self.root / "home"),
      XDG_CACHE_HOME=str(self.root / "cache"),
      **NO_GIT_CONFIG,
    )

  def archive(
    self, *arguments: str | Path, output: Path | None = None
  ) -> subprocess.CompletedProcess[str]:
    """Archive the tree, or what ARGUMENTS say, into OUTPUT."""
    return self.program(output or self.output, *(arguments or ("--tree", self.tree)))

  def prepared(self, *arguments: str | Path, **options: Path) -> Path:
    """The archive of a run that must succeed."""
    result = self.archive(*arguments, **options)
    self.assertEqual(result.returncode, 0, result.stderr)
    output = options.get("output", self.output)
    digest = hashlib.sha256(output.read_bytes()).hexdigest()
    self.assertEqual(result.stdout, f"{digest}  {output}\n")
    return output

  def assert_refused(self, result: subprocess.CompletedProcess[str], *words: str) -> None:
    """One line on stderr holding WORDS, and no output."""
    self.assertEqual(result.returncode, 1, result.stderr)
    self.assertEqual(len(result.stderr.splitlines()), 1, result.stderr)
    for word in words:
      self.assertIn(word, result.stderr)
    self.assertEqual(list(self.root.glob("out*")), [])

  def test_the_layout(self) -> None:
    found = contents(self.prepared())
    expected = TREE | {f"lib/lib/{name}": content for name, content in LIBRARY.items()}
    expected |= {
      "packaging/libraries.toml": (self.tree / "packaging/libraries.toml").read_text(),
      "licences/orrery/LICENCE-GPLv3.txt": "GPL\n",
      "licences/wayland/LICENSE": "wayland's licence\n",
      "licences/lib/LICENSE": "the library's licence\n",
      "licences/protocols/a-v1.txt": "Copyright A\n  indented\n",
    }
    self.assertEqual(found, expected)

  def test_a_patch_is_applied(self) -> None:
    self.pin(patch=PATCH)
    found = contents(self.prepared())
    self.assertEqual(found["lib/lib/code.lisp"], "(patched)\n")
    of_library = {name for name in found if name.startswith("lib/")}
    self.assertEqual(of_library, {f"lib/lib/{name}" for name in LIBRARY})

  def test_a_patch_that_does_not_apply_is_refused(self) -> None:
    self.pin(patch=FAILING_PATCH)
    self.assert_refused(self.archive(), "lib: ", "fix.patch")

  def test_a_located_licence_text_is_used(self) -> None:
    self.pin({"code.lisp": "(original)\n"}, licence_file=None)
    write(self.tree, {"packaging/licences/lib.txt": "found elsewhere\n"})
    self.assertEqual(contents(self.prepared())["licences/lib/lib.txt"], "found elsewhere\n")

  def test_a_wrong_checksum_stops_before_patching(self) -> None:
    wrong = "0" * 64
    with self.subTest("fetched"):
      self.pin(sha256=wrong, patch=FAILING_PATCH)
      self.assert_refused(self.archive(), "lib: ", "SHA-256")
      self.assertEqual(list(self.cache.glob("*")), [])
    libraries = self.root / "libraries"
    stored = {
      "in the cache": (self.cache, ()),
      "in a library directory": (libraries, ("--libraries", libraries)),
    }
    for case, (directory, arguments) in stored.items():
      with self.subTest(case):
        self.pin(patch=FAILING_PATCH)
        write(directory, {"lib-1.0.tgz": "not the library"})
        self.assert_refused(self.archive("--tree", self.tree, *arguments), "lib: ", "SHA-256")

  def test_a_library_without_a_licence_text_is_refused(self) -> None:
    code = {"code.lisp": "(original)\n"}
    cases = {
      "no file": (code, "LICENSE"),
      "empty": (code | {"LICENSE": "\n"}, "LICENSE"),
      "none located": (code, None),
    }
    for case, (files, licence_file) in cases.items():
      with self.subTest(case):
        self.pin(files, licence_file=licence_file)
        self.assert_refused(self.archive(), "lib: ", "licence")

  def test_any_other_component_without_a_licence_text_is_refused(self) -> None:
    cases = {
      "orrery": ("LICENCE-GPLv3.txt", ""),
      "wayland": ("vendor/wayland/LICENSE", None),
      "a-v1": ("protocols/stable/a-v1.xml", '<protocol name="a"/>\n'),
    }
    for component, (name, content) in cases.items():
      with self.subTest(component):
        file = self.tree / name
        original = file.read_text()
        if content is None:
          file.unlink()
        else:
          file.write_text(content)
        self.assert_refused(self.archive(), component, "licence")
        file.write_text(original)

  def test_a_name_the_tree_lacks_is_refused(self) -> None:
    (self.tree / "orrery.jpg").unlink()
    self.assert_refused(self.archive(), "orrery.jpg")

  def test_a_symlink_in_the_contents_is_refused(self) -> None:
    (self.tree / "docs/link.md").symlink_to("one.md")
    self.assert_refused(self.archive(), "docs/link.md")

  def test_a_fetched_library_is_cached(self) -> None:
    published = self.pin()
    first = self.prepared().read_bytes()
    published.unlink()
    self.assertEqual(self.prepared().read_bytes(), first)

  def test_a_library_directory_is_all_that_is_read(self) -> None:
    published = self.pin()
    libraries = self.root / "libraries"
    libraries.mkdir()
    arguments = ("--tree", self.tree, "--libraries", libraries)
    self.assert_refused(self.archive(*arguments), "lib: ", "lib-1.0.tgz")
    published.rename(libraries / published.name)
    self.prepared(*arguments)
    self.assertFalse(self.cache.exists())

  def test_two_preparations_are_the_same_bytes(self) -> None:
    first = self.prepared()
    copy = shutil.copytree(self.tree, self.root / "elsewhere" / "tree")
    (copy / "docs/two.md").unlink()
    os.link(copy / "docs/one.md", copy / "docs/two.md")
    # deepest first, so that a directory is closed after what is in it
    for path in sorted(copy.rglob("*"), reverse=True):
      os.utime(path, (1, 1))
      path.chmod(path.stat().st_mode & ~0o222)
    self.addCleanup(lambda: run("chmod", "-R", "u+w", copy))
    second = self.prepared("--tree", copy, output=self.root / "out-2.tar")
    self.assertEqual(first.read_bytes(), second.read_bytes())
    with tarfile.open(first) as archive:
      members = {member.name: member for member in archive}
    self.assertEqual(list(members), sorted(members))
    for member in members.values():
      self.assertTrue(member.isreg(), member.name)
      self.assertEqual((member.uid, member.gid, member.uname, member.gname), (0, 0, "", ""))
      self.assertEqual(member.mtime, 315532800)
      mode = 0o755 if member.name == f"{TOP}/bin/tool" else 0o644
      self.assertEqual(member.mode, mode, member.name)

  def git(self, *arguments: str) -> None:
    who = {f"GIT_{role}_NAME": "test" for role in ("AUTHOR", "COMMITTER")}
    who |= {f"GIT_{role}_EMAIL": "test@example.invalid" for role in ("AUTHOR", "COMMITTER")}
    result = run("git", "-C", self.tree, *arguments, **NO_GIT_CONFIG, **who)
    self.assertEqual(result.returncode, 0, result.stderr)

  def repository(self) -> Path:
    """Make the tree a repository holding a copy of the program, and answer that copy."""
    program = self.tree / "packaging/archive.py"
    shutil.copyfile(PROGRAM, program)
    self.git("init", "--quiet")
    return program

  def test_a_revision_is_archived_as_committed(self) -> None:
    program = self.repository()
    self.git("add", ".")
    self.git("commit", "--quiet", "-m", "one")
    of_tree = self.prepared(output=self.root / "out-tree.tar").read_bytes()
    write(self.tree, {"src/a.lisp": "(edited)\n", "src/untracked.lisp": "(new)\n"})
    for arguments in ((), ("--revision", "HEAD")):
      with self.subTest(arguments=arguments):
        # no --tree: the program's own repository
        result = self.program(self.output, *arguments, program=program)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.output.read_bytes(), of_tree)

  def test_an_unknown_revision_is_refused(self) -> None:
    result = self.program(self.output, "--revision", "absent", program=self.repository())
    self.assert_refused(result, "absent")


# Printed by the build in the sandbox, after the load.
REPORT = """(progn
  (format t "~&SBCL ~a~%" (lisp-implementation-version))
  (with-open-file (in "/proc/net/dev")
    (read-line in)
    (read-line in)
    (loop for line = (read-line in nil)
          while line
          do (format t "INTERFACE ~a~%"
                     (string-trim " " (subseq line 0 (position #\\: line))))))
  (dolist (name (asdf:already-loaded-systems))
    (let ((directory (asdf:system-source-directory name)))
      (when (and directory
                 (not (uiop:subpathp directory (truename (sb-int:sbcl-homedir-pathname)))))
        (format t "SYSTEM ~a ~a~%" name (uiop:native-namestring directory))))))"""


@needs_a_build
class OfflineBuild(unittest.TestCase):
  """This checkout's archive, compiled with nothing but the SBCL that brings no
  libraries, the shared libraries and the release itself."""

  release: Path

  @classmethod
  def setUpClass(cls) -> None:
    root = temporary_directory(cls)
    archive = root / "release.tar"
    # The one use of the real library cache: its bytes are verified.
    result = run(sys.executable, "-B", PROGRAM, archive, "--tree", REPOSITORY)
    if result.returncode:
      raise RuntimeError(result.stderr)
    with tarfile.open(archive) as opened:
      opened.extractall(root, filter="data")
    [cls.release] = [path for path in root.iterdir() if path.is_dir()]

  def build(self, *hidden: str) -> subprocess.CompletedProcess[str]:
    """Load system orrery from the release, the libraries in HIDDEN taken out."""
    sbcl = shutil.which("sbcl-bare")
    assert sbcl, "sbcl-bare is not on PATH: run this in the development shell"
    # An empty directory over a library is that library taken out.
    taken_out = [word for name in hidden for word in ("--tmpfs", f"/release/lib/{name}")]
    command = [
      "bwrap",
      "--unshare-all",
      "--clearenv",
      *("--ro-bind", "/nix/store", "/nix/store"),
      *("--proc", "/proc"),
      *("--dev", "/dev"),
      *("--tmpfs", "/tmp"),
      *("--tmpfs", "/home"),
      *("--tmpfs", "/cache"),
      *("--setenv", "HOME", "/home"),
      *("--setenv", "XDG_CACHE_HOME", "/cache"),
      *("--setenv", "LD_LIBRARY_PATH", os.environ["LD_LIBRARY_PATH"]),
      *("--ro-bind", self.release, "/release"),
      *taken_out,
      sbcl,
      "--no-sysinit",
      "--no-userinit",
      "--non-interactive",
      *("--load", "/release/packaging/release.lisp"),
      *("--eval", '(asdf:load-system "orrery")'),
      *("--eval", REPORT),
    ]
    return run(*command)

  def test_the_archive_builds_offline(self) -> None:
    result = self.build()
    self.assertEqual(result.returncode, 0, result.stdout[-4000:] + result.stderr[-4000:])
    report = [line.split(" ", 2) for line in result.stdout.splitlines()]
    self.assertEqual([line[1] for line in report if line[0] == "INTERFACE"], ["lo"])
    systems = {line[1]: line[2] for line in report if line[0] == "SYSTEM"}
    self.assertEqual(systems["orrery"], "/release/")
    self.assertEqual(systems["com.inuoe.jzon"], "/release/lib/jzon/src/")
    outside = {name: path for name, path in systems.items() if not path.startswith("/release/")}
    self.assertEqual(outside, {})

  def test_a_missing_library_is_named(self) -> None:
    result = self.build("jzon")
    self.assertNotEqual(result.returncode, 0)
    self.assertIn('Component "com.inuoe.jzon" not found', result.stdout + result.stderr)


if __name__ == "__main__":
  unittest.main()
