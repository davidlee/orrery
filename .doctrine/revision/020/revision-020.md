# REV REV-020 — SL-017: the arrangement survives an orrery restart (PRD-001 FR-023, OQ-3)

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

The user moved surviving an orrery restart (within one river session) into
v1 on 2026-12-07 and sliced it as SL-017. No requirement covered it, and
PRD-001 OQ-3 was open. SL-017's design needs a requirement to cite, so this
revision lands before design rather than at reconcile. Drafted by Claude from
SL-017's research (`.doctrine/slice/017/research/research.md`); the user
approved the wording on 2026-12-07 (reply: "approve as drafted").

## Changes to PRD-001 (modify, manual)

1. **New requirement FR-023** (functional), "The arrangement survives an
   orrery restart". Statement: When orrery restarts while river keeps running,
   the new orrery resumes the arrangement the old one left. Criteria:
   1. The contexts are as before: their names, sequence order, new-window
      settings, and which one is current.
   2. Each context's layout is as before: containers, their layouts and
      parameters, window order, and floating windows with their boxes. Every
      window river still has is where it was, in every context that held it.
   3. Focus is as before: the focused window, and the active child of each
      container.
   4. A window that closed while no orrery ran leaves no gap. A window that
      opened while no orrery ran joins as a new window.
   5. orrery reports a saved state that is missing, unreadable, incompatible,
      or from an earlier river session, and starts fresh. Startup never fails
      because of it.
   6. An orrery that ends without stopping cleanly (a crash or a kill) resumes
      from state at most a few seconds old.
   7. Saving never delays window management.
2. **§ 8 OQ-3**, resolved in part. After: "Within one river session: yes, by
   river's window identifier (FR-023). Across a session restart: post-v1
   (IDE-014). App id was rejected as a key, because it doesn't identify a
   window."
3. **§ 3 "Arrangement is kept"**. Before: "Changing a layout, switching
   context or losing an output never discards it". After: "Changing a layout,
   switching context, losing an output or restarting orrery never discards
   it".
4. **§ 6 Startup** gains: "When river already has windows from an earlier
   orrery, the new one resumes the arrangement that orrery left (FR-023)."

REQ-003 criterion 3 is unchanged: FR-023 adds the state to its takeover.
