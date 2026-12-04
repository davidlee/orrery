# REV REV-002 — PRD-001: tabbed containers and window chrome move into scope

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

PRD-001 lists tabbed containers in "Later" (OQ-9, resolved 2026-12-03: not
before v1). Since then SL-004 builds tabbed containers structurally (`overlay`
containers, REQ-025's one-member case), and SL-005 draws their tab bars and
window chrome (borders, gaps, server-side decorations). SL-005's OQ-1 asked
whether the PRD needs amending; the user answered "amend" (2026-12-04).
SL-005 research (revision candidate 1) also found that §2's out-of-scope line
"Compositing, rendering … river owns these" contradicts WM-drawn chrome.

The user agreed the drafted passages on 2026-12-04 (reply: "asreed", a typo
of "agreed").

## Changes (PRD-001, prose; manual landing)

1. §2 In scope, new bullet after "Multiple outputs, …":
   - after: "Tabbed containers: an `overlay` container shows one child at a
     time under a tab bar drawn by the WM; a container with one tab stays
     visibly a container. Window chrome: borders marking focus, gaps between
     tiles, and server-side decorations."
2. §2 Later:
   - before: "Tabbed and stacked containers: one window shown, with a title
     bar per window in a row (tabbed) or a list (stacked). A container with a
     single tab stays visibly a container. Needs title bars drawn by the WM
     (the overlays above). Wanted soon after v1 (§8 OQ-9)."
   - after: "Stacked containers: one window shown, with a title bar per
     window in a list. Needs WM-drawn title bars (§8 OQ-9)."
3. §2 Out of scope:
   - before: "Compositing, rendering, input device configuration, …"
   - after: "Compositing and rendering of client surfaces, input device
     configuration, …"
4. §8 OQ-9, appended: "**Amended 2026-12-04 (author):** tabbed containers
   moved into scope; SL-004 builds the structure, SL-005 draws the bar.
   Stacked containers stay in Later."
