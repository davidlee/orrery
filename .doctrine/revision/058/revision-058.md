# REV REV-058 — reconcile SL-053

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-053 delivered the shared project library, its host in the WM, the project
commands and the application roles. SPEC-001 still describes `spawn`, startup and
shutdown as they were before it; SPEC-008 reads as a plan; SPEC-003, SPEC-005,
SPEC-006 and PRD-003 do not mention what was delivered; REQ-070 to REQ-073 are
pending.

## Reconcile narrative

Source: RV-307 (SL-053 audit), § Reconciliation Brief.

- [RV-307 F-3] SPEC-001 § Startup and shutdown: `spawn`'s two forms, its
  directory and its checks; the first project load; a new § The project host
  (ticket, gate, outcome, retirement); teardown retires the host; the bounded
  wait for an admitted commit in `main` and in `stop`. § Concerns: the host's
  lock and gate join the shared objects. Two sources added.
- [RV-307 F-4] SPEC-008: present tense, SBCL only, sources over `projects/`. It
  stays `draft`, as every spec here is.
- [RV-307 F-4] REQ-070 to REQ-073: active, on SL-053's coverage. Evidence, in
  `projects/t/`: `declarations.lisp`, `relations.lisp` (070); `paths.lisp` (071);
  `system.lisp`, `snapshots.lisp`, `reload.lisp`, `publication.lisp` (072);
  `exports.lisp`, `publication.lisp` (073).
- [RV-307 F-5] SPEC-005 § The exports, § Defaults: the project path settings,
  roles, terminal adapters, picker settings and project readers; the roles are
  settings, not an extension kind.
- [RV-307 F-5] SPEC-003 § The sequence: what the `project` attribute means.
- [RV-307 F-5] SPEC-006 § Modes: `project-mode`.
- [RV-307 F-5] PRD-003, Promoting a prototype: SL-053 promoted the rest.

The user agreed to the drafts, to this approval and to closing SL-053 on
2026-12-24 ("y").
