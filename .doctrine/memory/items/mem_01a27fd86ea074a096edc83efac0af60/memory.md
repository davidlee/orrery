`just perturb` writes its log to $TMPDIR/orrery-perturb-all.log, which is in a directory nix develop deletes. To keep the log, set TMPDIR inside the shell: `nix develop -c env TMPDIR=/tmp/x just perturb`. Keep it short. The control-socket tests make their sockets below it, and a Unix socket path holds 107 bytes: under .doctrine/state/slice/037/perturb-tmp four workers hung and the run never ended (2026-12-17). That the length is the cause is inferred from the paths and from the pass under /tmp/sl037p; the hung tests were not examined.
Seen again 2026-12-28: with a 57-character TMPDIR the run ended, but 14 tests failed, most
of them session tests with "the init file never ran; see river.log". The same code passed
with nix's default TMPDIR (/tmp/nix-shell.XXXXXX). To keep the log, leave TMPDIR alone and
copy the log out before the shell exits:
`nix develop -c bash -c 'just perturb; rc=$?; cp "$TMPDIR/orrery-perturb-all.log" <dest>; exit $rc'`.
