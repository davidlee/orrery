# IMP-272: A tech spec for the installed session: supervisor, saved image and installed layout; the lock into SPEC-001

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised by RV-320 F-8 (`doctrine review show RV-320 -f F-8`). The user agreed on 2026-12-30 to
assess the spec coverage in SL-057's reconcile and to write any new spec afterwards, here.

## Coverage census: what SL-057 added with no spec

Bounded: every spec's source anchors, and the governance that names these files. Sizes are
line counts. The code was not read again, and no anchor was found stale. "Coverage" here means
which spec governs a file, not `doctrine coverage`.

| Area | Lines | Today |
|---|---|---|
| Session supervisor (`packaging/orrery_session.py`): who ends the desktop, readiness, retry limits, the published environment, the ready hook | 617 | **dark**: DEC-512, DEC-513 and documentation only |
| Saved image (`packaging/{image,build-image}.lisp`, `build-image`, `check-image`): what is made anew at each start | 159 | **dark**: DEC-511 and `packaging/README.md`. SPEC-001 covers it from `run-session` on |
| Release archive, installer and recipes (`archive.py`, `install`, `compare_packages.py`, `PKGBUILD`, `libraries.toml`, `protocols/`) | about 580 | **dark**: DEC-509, DEC-510 and `packaging/README.md`. ADR-001 names `protocols/` |
| Lock and reports (`src/model/lock.lisp`, `src/session/{lock,reports}.lisp`) | 120 | **dark**: DEC-514. SPEC-010 covers the message it shows |
| Wake service, client environment, startup | | covered: SPEC-001, by REV-071 |

## Proposed boundaries

1. **One new tech spec, "The installed session"**: C4 container, parent SPEC-007, beside
   SPEC-001, because the supervisor is a process of its own that outlives orrery. It owns
   supervision, the published environment, the hook, the image's start and the installed
   layout. The contract between the two processes (the two ready lines, the exit status, the
   saved environment pairs) is stated once and cited from the other side.
2. **How a release is made** (pins, archive, recipes) stays in `packaging/README.md` and
   DEC-509 to DEC-511, cited by that spec. It is build tooling, not a part that runs.
3. **The lock and reports** go into SPEC-001 as a short section with three anchors. They are
   too small for a spec, and run on the WM thread by the wake service.

Draft from: SL-057's design.md, DEC-508 to DEC-516, `packaging/README.md`, `docs/session.md`,
and the header of `src/session/lock.lisp`.

## Open questions

- Does it descend from PRD-003 (the platform surface, REQ-047) or PRD-001? Neither has a
  requirement that a failed session returns to the login screen; one is probably needed.
- RSK-016's repair changes the ready-line contract. Doing it first saves writing it twice.
- DEC-510's title says that drift is checked "in CI". It is a recipe of the gate, `just
  protocol-drift`; the repository has no CI. To amend when this is written.

## Progress

2026-12-30: SPEC-011 is written, as a draft, with REQ-092 to REQ-097. REV-073 holds the changes
to accepted texts, for the user's approval: the lock in SPEC-001, SPEC-011 in SPEC-007, the
exception for a session that keeps failing in PRD-001 and REQ-003, and DEC-510's amendment.

- **Descent:** PRD-001, as SPEC-001's. REQ-003 is what the supervisor meets, once it allows for
  the end of a session that fails. PRD-003's platform requirement (REQ-047) is about declared
  dependencies.
- RSK-016 is resolved, so the ready lines are written up as they now are.

2026-12-30: the user approved REV-073, and it is applied.
