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

## Causes (2027-01-02)

Two separate faults, both in the tests.

1. **The order.** Proved: with river's answer to the WM thread's first sync delayed by 1 s (a temporary edit of `run`), both startup
   tests fail every time and `a-refused-bind-is-never-ready` passes. If the init file stops orrery first, "managing" is never
   printed: `ready-p` is false for a WM that is stopping. "startup-complete" can also come before "managing".
2. **The type error.** `wait-for-pid-and-display` (`t/headless.lisp`) can read the marker file after the init file has created it
   and before it has written it. `uiop:split-string` answers NIL for an empty string, and `parse-integer` of NIL is that error
   (the call was reproduced; that it was the cause in that run is inference). Every test that uses `with-fixture-session` is exposed.

Nothing needs the order. DEC-432 says what "managing" means, not that it comes before the init file. The supervisor notes the two
lines separately, and a stop from the init file is a failure with or without "managing", because "startup-complete" is missing. River's
init script only restarts noctalia at the line; an orrery that stopped first needs no noctalia, and the next one prints its own.

## Sketch (proposed 2027-01-02)

1. `startup-is-complete-once-the-init-file-has-returned`: check only that "init file: done" comes before "startup-complete".
2. `a-stop-from-the-init-file-leaves-startup-incomplete`: drop the check for "managing". The marker shows that the init file ran.
   `a-refused-bind-is-never-ready` still checks, by waiting, that a session prints "managing".
3. `wait-for-pid-and-display`: an empty marker file counts as not yet written. A unit test first, which fails with the type error.
4. SPEC-011 § What counts as a failure says that the init file "runs after the managing line". Correct it: the init file has no
   deadline because the WM thread prints the line without waiting for it.

`main` is unchanged. The alternative is that `main` waits for "managing" before it loads the init file. That wait must also end when
river refuses the bind, when there is no layer shell and when the WM thread ends: more mechanism, for an order nothing relies on.

Left out: `scripts/check-config` reports the init file's warnings from the "managing" line on, so it can miss one printed earlier.
It is a separate small issue, to be filed.

## Done (2027-01-02, sketch agreed by the user)

- The four changes of the sketch. The decision about a report's text is now a pure function, `reported-pid-and-display`
  (`t/fixtures/processes.lisp`). Its unit test failed first with the suite's own type error.
- With river's answer delayed as above, the three tests pass. With "startup-complete" written before the init file (a seeded fault),
  both startup tests fail, as they should.
- One more of the same kind, found by the repeated runs (1 of 8 failed): `fixture-project-directory-resolution-fallbacks`. The
  `project-attributes` fixture wrote its marker first and defined its commands after, so a slow session was asked for a query it did not
  have yet. The marker is now its last form. With a 2 s sleep before the definitions, two tests failed before the move and none after.
- The gate and `just isolation` are green. Integration on two cores: 10 of 10 runs pass. `just perturb` was not run: no rule,
  parameter or test of one changed.
- ISS-106 holds the `check-config` gap.

To force these races without load: delay `request-ready` in `run`, or sleep in the fixture's init file. Run a single test from a
workspace with `CL_SOURCE_REGISTRY` set to that workspace, as the justfile does; the inherited one names the main checkout.
