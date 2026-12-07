# ISS-022: Integration runs of main leave orrery-wayland-N.state files in the real XDG_RUNTIME_DIR

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-017 PHASE-10 (C7, 2026-12-07). Since `main` restores and saves
(d44f4422), every integration test that runs `scripts/session` under a
headless river (t/session-script.lisp, `launch-session-river`) inherits the
host's `XDG_RUNTIME_DIR`, so `restart-store` gives a real path and the saver
writes `$XDG_RUNTIME_DIR/orrery-wayland-N.state` there. One integration run
left 18 such files in /run/user/1000 (not deleted).

Harm: litter only, as far as seen. A later real river on the same display
name refuses the file (another river session, DEC-198) and replaces it at its
first save. A test that reads a stale file would see the same refusal.

Fix direction: give the session-script river launches an `XDG_RUNTIME_DIR`
of the test's own (a fresh 0700 temporary directory). SL-017 PHASE-12/EX-1
adds that argument to the launch helper for the kill test; applying it to
every session-script launch would close this.

Resolved by 5d0ee058 (SL-017 C8, 2026-12-07): `launch-headless-river` takes
`:xdg-runtime-dir`; `launch-session` passes `runtime-directory-in
*session-directory*` (mode 0700), so river's socket and the state file stay in
the test's directory. Proof: `stat` of /run/user/1000/orrery-* before and after
one `just integration` (989 / 0) and a concurrent 19-row perturb: no mtime
changed, no file added. The 18 earlier files are left for the user to delete.
