# Implementation Plan SL-057: Install without Nix: a standalone orrery on stock river, packaged for Arch

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

```text
the image              the session          the behaviour
01 protocols,
   interfaces
 |        \
03 archive 02 session start ------+----------------+
 |        /        \              |                |
04 image            05 supervisor |             06 messages, wakes
   \               /                               |
    08 stock River, the suites                  07 lock
              \                                   /
               09 starter files and documentation
                              |
               10 installer and both packages
                              |
               11 headless evidence
                              |
               12 clean Arch login
```

`commitment-ledger.toml` quotes the design's commitments beside the criteria
that satisfy them.

## Sequencing & Rationale

- **Phases run one at a time, in number order.** 05 (Python, new files), 06 and
  07 (Lisp) do not need each other, so they could run beside each other if time
  matters.
- **The saved image comes early** because it holds the most risk that is
  particular to this slice. The research prototype ran a session with most of
  its fixes, never all of them together.
- **Interfaces before the image.** A saved address of a Wayland interface
  crashes the new process. The rebuild can be tested in one process first; the
  image then shows it across two.
- **The archive before the image**, so the image is never built from anything
  else, and a missing library is found by the build that will ship.
- **The supervisor needs only two printed lines from orrery**, so its fault
  tests use stand-in children and take seconds.
- **The suites learn to select an executable in 08**, before there are packages.
  The control on that selection (RV-317 F-6: a source process must not pass for
  the image) then exists before any evidence depends on it.
- **Documentation before the packages**, since they install it.
- **Evidence last, on final packages.** A fault found in 11 or 12 changes the
  packages, so the runs it touches are repeated.

## The routed review findings

RV-317 left five obligations for the plan. Each is a criterion that cites its
finding:

| finding | what is shown | criterion |
|---|---|---|
| F-1 | a child that ignores TERM is killed and reaped, per role | PHASE-05/EX-4 |
| F-2 | a signal to the outer process during a retry ends River | PHASE-05/EX-5 |
| F-3 | a lost supervisor connection ends the session with stderr held open | PHASE-05/EX-6, at the greeter PHASE-12/EX-6 |
| F-5 | both lock deadlines, one fallback, warning cancelled | PHASE-07/EX-3 |
| F-6 | a source process in the image's place is refused | PHASE-08/EX-6 |

## On-screen messages

The design reports a missing tool "through Orrery's own display". Orrery has no
such display: its only popup, `report-to-user`, runs noctalia and does not look at
what came of it. The user decided on 2026-12-29 (DEC-514, amended): noctalia when it
is available, so that messages look alike, and orrery's own message otherwise.

```text
report-to-user ──► stderr
       │
       └─► noctalia ── succeeded ──► done
              │
              └─ missing, failed, or silent for 1 s ──► orrery's own message
lock messages ─────────────────────────────────────────► orrery's own message
```

- **Available means that it answered.** An installed noctalia that is not running
  would otherwise swallow the message.
- **Lock messages do not try noctalia.** They appear when noctalia has just failed to
  lock, or is missing. The design wants them without a notification daemon.
- **Orrery's own message is one more chrome item**, since orrery already draws text on
  surfaces placed anywhere on the screen: one line in a box, in the style's font and
  colours, centred near the top of the output that has the focus, above windows, for
  four seconds or until a newer one. It takes no input and no focus. The user judges
  its look before the phase ends.

This adds the chrome files to those the design lists.

## Choices the design leaves open

Each is a realisation of the design, not a change to it. Those that differ from
its words are variances in the commitment ledger.

| point | choice |
|---|---|
| "CI compares the inputs" | the repository has no CI service. The comparison is a `just` recipe in the gate |
| "add quit" | the command exists; the phase adds its key |
| timers | the lock's and the message's timers are the third case at which DEC-453 says to unify orrery's self-wakes. PHASE-06 does it |
| where stale sockets are removed | inside the function that checkout and image share |
| swaylock starts, then fails | reported at the second deadline, as the design's general rule says |
| an init.lisp that fails | counts as returned: orrery reports it and goes on today, so startup is complete and a later quit costs nothing |
| the marker lines | on stderr, beside `orrery: managing` |
| one archive for both packages | the archive is reproducible to the byte, from a Nix store copy too. The Nix build makes it itself and its digest is compared with the one Arch used, with nothing published |
| Noctalia fails and swaylock is not installed | "Screen still unlocked…" at once: no locker is left to try |
| River under Nix | the flake's pinned fork, on the wrapper's PATH. Outside Nix the fork stays unpackaged |
| packaging tests | Python `unittest` files. They start processes, sandboxes and containers, and Python is already a dependency |
| test-only protocols and FiveAM | from the test environment, not the archive. Arch and nixpkgs both have them |
| the Arch container | docker, since the host has no podman |

## Notes

- **PHASE-06 is one of the larger phases.** The wake service comes first in it, since a
  message's end needs it.
- **Two Arch containers.** One has no SBCL: the installed image is probed there, a
  mapped window included. The other has SBCL, FiveAM, wtype, an `sbcl` wrapper that
  puts the libraries in ASDF's registry, and an `orrery-run` (research/raw/arch.md
  § 5). It runs the source suite, and, with the package installed, the external
  cases, which are Lisp tests.
- **Shipped keys have no test.** STD-001 forbids one, and `just perturb` empties
  the keymaps. They are read in the source and pressed in the guest. 06, 07 and 08
  add defaults, so each runs `just perturb` at its end.
- **The stand-in executable in 08 is a local build** of the image. The same cases
  run again on the installed packages in 11.
- **ISS-047** (generated destroy functions that name an undefined function) is in
  the vendored generator. Orrery calls none of them, so the slice leaves it.
- **`scripts/session`, `scripts/promote` and the author's River init** are not
  changed beyond the shared start function.
- **The governing texts** that the design lists are revised at reconcile. Specs
  that this plan adds to that list: SPEC-010 (chrome), for the message.
