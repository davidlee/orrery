# REV REV-048 — reconcile SL-040

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-040 landed RFC-007's drag model. SPEC-006 and one criterion of REQ-069 still
described what it replaced.

## Reconcile narrative

SL-040 retired the swap drag. Approved by the user in session, 2026-12-20 ("yes" to the
proposed text), driven by RV-266.

- **SPEC-006** (RV-266 F-13, and F-5 for the zoom rule). "Pointer drags" described the
  `:swap` kind, its premises and its release; it now describes the `:move` carry, its
  stored proposal and hint, and the release guards. "Presses on bars" said only a
  float's bar drags; every bar now does, for a left chrome press. The stuck grab
  (RSK-012) and the touch hold (REV-043) leave the concerns.
- **REQ-069**, the Alt criterion (DEC-387). Before: "Holding Alt at the drop swaps the
  dragged window with the window under the pointer instead. Pressing or releasing Alt
  mid-drag changes the outcome." After: "Holding Alt swaps the dragged item with the one
  under the pointer instead. Pressing or releasing Alt mid-drag changes the outcome, and
  the drop does what the marker showed at the release." Its status stays `pending`: the
  cursor criterion waits for IMP-066 (DEC-368).
