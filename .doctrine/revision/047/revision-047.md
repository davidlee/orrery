# REV REV-047 — reconcile SL-042

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-042 (ship the noctalia picker in `contrib/noctalia`; promote the query
fields and the held-window attach it reached internals for) is implemented and
audited (RV-265). The control interface spec still lists the old query fields
and has no `plan` query; two more specs and REQ-007 miss the held-window attach,
the shared zoom step and the snapshot's window size. Approved by the user in
session, 2026-12-19 ("y" to the drafted reconcile, including the three specs
the audit brief did not list).

## Reconcile narrative

- [RV-265 brief; C-242] SPEC-001 § Control interface: `contexts` gains
  `recency`; `windows`/`orphans` gain `identifier`, `width`, `height`; `tree`
  items gain `rule`, `params`, `app_id`, `title`, `weight`, `width`, `focused`,
  `minimised`; the `plan` query; the `:params` and `:number` encodings.
  [RV-265 F-1] Event stream: the event window carries the query's
  `identifier`, `width`, `height`; a resize alone sends no event.
  Verification row for the query and plan tests.
- [reconcile gap, user agreed] SPEC-004 § the two values: the snapshot holds
  each window's reported size beside its title and app id (RV-265 F-1).
- [reconcile gap, user agreed] SPEC-003 § Attach, detach and move: a held
  window in the current context is focused by `attach-window` (DEC-380).
  § Zoom: `replan` and `display-plan` share `zoomed-plan`.
- [RV-265 brief; C-102, C-244] REQ-007: acceptance criterion for attaching a
  held window (DEC-380).

Decisions amended directly (knowledge records, appended paragraphs): DEC-096
(by DEC-380, C-243), DEC-117 (stale focus-window note; SL-042 fields, C-245).
Backlog: IMP-146, IMP-147, IMP-148 resolved (C-246); IMP-139 noted.
