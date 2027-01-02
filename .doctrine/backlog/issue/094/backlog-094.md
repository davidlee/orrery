# ISS-094: a-stop-from-the-init-file-leaves-startup-incomplete can fail on a loaded machine

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Seen once by SL-058 PHASE-08, with the machine's load at 24, and in none of seven other runs. No source or test of it
changed in that phase.

The session exits 0, but its log lacks "orrery: managing". Inference from the test's order of events: the init file's
stop can come before the manager's first line. STD-004 asks a test to wait for an event.

Seen again on 2027-01-02, in a `just perturb` held to two cores (`nice -n 19 taskset -c 0,1`). In the same run
`startup-is-complete-once-the-init-file-has-returned` failed too, with "init file: done" logged just before "orrery: managing":
the init file can finish before the manager's first line. Under the same perturbations and no core limit, each passed 3 of 3.
`switch-timing-is-under-the-bound` also failed under that limit (p95 76 ms; 12 to 13 ms without it), so perturb needs more than
two cores.

2027-01-02, CHR-065: on the parent commit too, a two-core integration run fails in one of these two tests now and then (3 of 13
runs); `main` loads the init file without waiting for the "managing" line, which the WM thread writes, so the order both tests
assert is not guaranteed (inference from `main` in `src/session/main.lisp`).

Since CHR-065 landed (`18ff5861`) nearly every two-core integration run fails in one of the two, and one failed in
`a-refused-bind-is-never-ready` (a type error, NIL for a string; cause not looked into). Full-speed runs pass: 3 of 3, and a whole
`just perturb`. Why CHR-065 made it more frequent is not known; its notes hold what was ruled out.
