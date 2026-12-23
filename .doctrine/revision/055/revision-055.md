# REV REV-055 — reconcile SL-049

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

## Reconcile narrative

Source: RV-287 (SL-049 audit), § Reconciliation Brief. User agreed to the
drafts on 2026-12-23 ("yes").

- [RV-287 F-6] SPEC-001 (row 1, modify): § Startup and shutdown gains the
  ready line's meaning (DEC-432). § Shutdown: the two steps describe the new
  phase order and the one re-request per stop (DEC-424, DEC-431); how `main`
  alone ends the process, the shutdown claim and SIGTERM (DEC-425, DEC-430);
  stop's one deadline and answers, with `*wm*` cleared only by tear-down
  (DEC-423). The ISS-043 and RSK-009 sentences go. § Control interface: the
  launcher-only stale-socket removal (DEC-426).

Decisions are not REV targets (`revises` takes SPEC, PRD, REQ, ADR, POL,
STD). They were amended in their bodies with `doctrine knowledge edit
--body-mode append`, as earlier amendments to them were, and are recorded
here so the reconcile has one account:

- [RV-287 F-7] DEC-062: last-resort clause (a process exit skips the first
  phase).
- [RV-287 F-8] DEC-121: note that DEC-426 supersedes "scripts/session does
  not remove it", with its residual.
- [RV-287 F-4] DEC-423: `:exiting`; worst case is `:timeout` plus a started
  `end-session`.
- [RV-287 F-3] DEC-425: (3) stands for SIGTERM; `without-interrupts` guards
  only the step into the cleanup.
- [RV-287 F-5] DEC-432: (2)'s kill is checked against `/proc/PID/comm`;
  reused-pid residue accepted.
