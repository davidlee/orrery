# Review RV-059 — reconciliation of SL-011

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Mode: conformance. Surface reviewed: code head b4c8677c (PHASE-08, after the
2026-12-06 metaedit rewrite; map in SL-011 notes § Implementation run), checked
out in jj workspace `.worktrees/audit-sl011` because SL-012 is active in the
main working copy. Ledger written in the main tree.

Lines of attack:

1. Gate on the audited tree: `just test`, `just lint`, `just integration`,
   `just style-independence` (POL-001, POL-002).
2. RV-047 F-1..F-6 (routed probe/control): the raiser's deferred verification,
   each against the plan criterion its obligation became and the negative
   control recorded red (user ruling: verified at audit).
3. `slice conformance`: undeclared and undelivered cells; delta registry
   hygiene (ranges swept foreign commits, pre-rewrite ids).
4. Design variances logged during the run (notes § Autonomy log, "deferred"
   and "variance" lines): stop join vs configurable deadlines; bind→lstat
   window; step 5 shutdown vs close; client err line; bad-arguments text;
   conversion count; exit-session text helper; `doc` field;
   compile-time type registry; `*definition-stage-hook*`.
5. STD-001: tests that drive shipped `commands`/`contexts`/`windows` entries.
6. Coverage gaps: shipped `context`/`window` types; `cycle-rule`.
7. Open items: ASM-003 settled; design § Governance changes for reconcile;
   ISS-014, ISS-015 scope.

Invariants held: design.md (locked, run rev 56) and plan.toml EX/VT/VA/VH;
ADR-002 (only the WM thread touches state), ADR-003 (pure below, thin above);
POL-001, POL-002; STD-001..003.

## Synthesis

SL-011 delivers what design.md (locked, run rev 56) describes. The audited
tree is b4c8677c, plus one audit patch (below). Gate on b4c8677c, in its own
jj workspace: `just test` 4388/0, `just lint` 0 warnings (builds orrery-cli,
shellcheck), `just integration` 779/0, `just style-independence` pass. The
patched tree's gate and full perturbation run are recorded under § Audit gate.

Route through the system, one request:

```
bin/orrery ─ JSON line ─▶ socket thread (src/session/control.lisp)
                            read (deadline, octet limit) ─▶ answer:
                            parse-request / validate-request (src/model/control.lisp, pure)
                            ─▶ call-in-wm ─▶ WM thread: perform-call
                               (resolve designators, collect refusals/warnings)
                            ◀─ outcome ─▶ outcome-reply ─▶ write (deadline), close
```

The behaviour that carries the trust boundary is socket ownership: start
never removes a file it finds (bind is the exclusive claim), and stop unlinks
only while the path still has the device and inode recorded at bind, with the
listener still open so the inode cannot be reused. RV-047 F-1 (the slice's
only blocker) is verified against the tests that pin this and the controls that
broke it (J reclaim → 19 failed, E no ownership check → 4). RV-047 F-1..F-6
are now verified; RV-047 is done.

Findings: one major, a regression the slice caused (F-1: `main` now starts a
socket, and the session-script tests put it in the user's runtime dir,
ISS-015). Three code defects fixed in the audit patch by the user's choice
(F-3 stop's join derived from the deadlines; F-5 `commands` gives the full
docstring as `doc` and its first line as `summary`) or by obvious fix (F-9
`just perturb`). Three design-text gaps for reconcile (F-4, F-6, and F-2's
selectors). Two variance sets confirmed aligned (F-7 plan detail, F-8
STD-001).

Audit patch (workspace `audit-sl011`, one commit on b4c8677c):
`t/session-script.lisp` (socket at the test's own path; new check),
`src/session/control.lisp` (`join-bound`), `t/control-headless.lisp` (new
stop test; two tests state 1 s deadlines), `src/session/command-table.lisp`
(`doc`, `summary`), `t/control.lisp`, `justfile` (`perturb`),
`scripts/perturb-defaults.lisp` (header). Each new check was red before its fix.

Standing risks, consciously carried:

- The check-to-unlink and bind-to-lstat residuals (another process of the
  user replacing the live socket in a microsecond gap). Accepted by the user
  in RV-047 F-1; F-4 names the second one in the design.
- RSK-007: requests run while the session is locked.
- A stale socket after a crash leaves the next orrery without a socket until
  it is removed by hand (the report names the command). `scripts/session`
  does not remove it (the unanswered DEC-121 fourth-round offer stays open).
- ISS-014 (window picker shows only ids under noctalia dmenu) is a picker
  presentation issue outside this slice's scope; backlog.
- RV-050 (design pass waived by the user at relock) stays unconcluded with no
  findings; the user ruled it is not reopened.

Doctrine sources that bear on the decisions here:
- RV-047 — the design review whose six routed findings this audit verified
  (`doctrine review show RV-047`).
- DEC-121 — the server's ownership rule as amended by the user
  (`doctrine show DEC-121`).
- STD-001 — basis for F-8 and target of F-9's REV (`doctrine show STD-001`).

## Reconciliation Brief

### Per-slice (direct edit)

- F-2 — selector registry: `doctrine slice selector add` design-target for
  `t/shutdown.lisp`, `t/cold-cache.lisp`, `t/commands.lisp`,
  `t/context.lisp`, `t/session-script.lisp`; conformance then reads clean.
  Mirror: design.md § Code impact rows for the five files (call-in-wm tests,
  cold compile, command/context refusal tests, session-script socket path).
- F-3 — design.md § The socket server, Stop step 4: "join it, at most 2 s" →
  "join it, at most the larger of 2 s and the read and write deadlines
  together"; § Serving's bounds paragraph likewise.
- F-4 — design.md § The socket server: step 5 "shut down the connection being
  served; the serving thread closes it" with the reason; name the
  bind-to-lstat window beside the accepted check-to-unlink residual.
- F-5 — design.md § Queries, the three queries: `commands` fields `name`,
  `kind`, `parameters`, `doc` (the whole docstring), `summary` (its first
  line); line `name`, `kind`, `summary`.
- F-6 — design.md § The client, exit table: exit 1 stderr is `ERR: MESSAGE`,
  the reply's err name and message.
- F-1 — design.md § Verification, Headless: the session-script tests keep the
  socket at a path of their own (ISS-015 closes at /close).

### Governance/spec (REV)

- F-9 — STD-001 § Verification: name `just perturb` (which sets ORRERY_CLI)
  in place of the bare `sbcl --script scripts/perturb-defaults.lisp` → REV
  modify.
- The design's § Governance changes for reconcile list stands unchanged:
  REQ-020 (criteria name the queries and the `-` pipeline; status off
  pending), REQ-027 AC3 (the socket thread reads the immutable command table),
  REQ-028 and SPEC-001 (`call-unwound` outcome; close SPEC-001's gap note; a
  control-interface section), PRD-002 (request, reply, query, command table,
  designator, refusal; `cmd` keys both kinds), PRD-001 (OQ-6 closes;
  § External control names the mechanism), DEC-090 (id format is an external
  promise), DEC-103 (pull form of attach; typed refusals), IMP-056 (body: on
  by default, 0600; relative values remain), IMP-060 (done). SPEC-001's
  control-interface section should carry F-5's `summary` field and F-3's join
  rule.

## Audit gate

Patched tree (b4c8677c + ad9e0e0d, workspace `audit-sl011`): `just test`
4390/0 · `just lint` 0 warnings · `just integration` 782/0 · `just perturb`
all 14 rows pass (POL-002). /run/user/1000 held only the live
`orrery-wayland-1.sock` after the run.

## Reconciliation Outcome

Audit fix landed on the trunk line 2026-12-06 with the user's agreement ("Land
it"): ad9e0e0d rebased as f898cbbc (change wokyvzsr), under the shared working
copy; workspace `audit-sl011` forgotten and removed.

### Direct edits applied

- F-2: selectors (design-target) added for `t/shutdown.lisp`,
  `t/cold-cache.lisp`, `t/commands.lisp`, `t/context.lisp`,
  `t/session-script.lisp`; design.md § Code impact gains their rows.
  Conformance: 0 undeclared, 28 conformant, 1 undelivered —
  `t/session-script.lisp`, which only the audit fix touches. That fix has no
  slot in the delta registry: `record-delta` keys rows by plan phase, and
  PHASE-08 cannot take it without losing its own range or sweeping in SL-012's
  commits. Residual accepted here; filed as doctrine friction observation
  01a24b18-20d6-79e3-9987-dbab90b2d80e.
- F-3: design.md § The socket server — Stop step 4 and § Serving name the
  derived join (larger of 2 s and the two deadlines together, `join-bound`).
- F-4: Stop step 5 shuts the connection down and the serving thread closes
  it, with the reason; the residual paragraph names the bind-to-lstat gap
  beside the check-to-unlink gap.
- F-5: design.md § The three queries — `commands` carries `doc` (whole
  docstring) and `summary` (first line); line is name, kind, summary. The user
  confirmed the new `summary` wire key ("Keep summary").
- F-6: design.md § The client — exit 1 stderr is `ERR: MESSAGE`.
- F-1: design.md § Verification, Headless — the session-script tests keep the
  socket at a path of their own (ISS-015, to close at /close).

All per-slice edits confirmed by the user ("yes") before writing.

### REVs completed

- REV-012 (`reconcile-sl-011`): done. STD-001 § Verification names `just
  perturb` (F-9); REQ-020 criteria rewritten and status → active; REQ-027 AC3;
  REQ-028 `call-unwound` criterion; SPEC-001 § Control interface (with F-5's
  `summary` and F-3's join), sources, responsibilities, gap note closed,
  QUE-002 answered, verification rows; PRD-001 § External control and OQ-6
  resolved; PRD-002 External-control terms. User reply: "Approve as drafted".
  Rationale in revision-012.md.

### Outside the REV (knowledge / backlog)

- DEC-090, DEC-103: dated notes (ids an external promise; pull attach, typed
  refusals).
- DEC-121: dated note amending point (10) to the derived join (RV-059 F-3) —
  beyond the brief, added with the user's agreement.
- IMP-060 resolved done. IMP-056 resolved done; relative value syntax split to
  IMP-081.
- Left for /close: ISS-015 (fixed by f898cbbc); ISS-014 stays in backlog;
  IMP-065 stays deferred; the DEC-121 `scripts/session` stale-socket offer is
  still unanswered.

Reconcile pass complete — handoff to /close.
