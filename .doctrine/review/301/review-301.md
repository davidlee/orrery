# Review RV-301 — reconciliation of SL-052

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Mode: conformance, self-audit. One agent drives both roles. Surface: the primary
tree at 35a52f50, code range 205b75bd..c32bbb10 (PHASE-01 to PHASE-09), the
fork module at tag `activation-3`, and the live config for PHASE-10.

Lines of attack:

1. **Recognition cannot mis-place or lose a window.** Every new window ends
   placed or held with a wake; a hold always ends; retries neither place twice
   nor settle early (design sec-04).
2. **An activation that arrives at an awkward time is harmless**: during a
   manage sequence, for a closed or destroyed window, late, twice, foreign.
3. **`spawn` with no keyword is unchanged**; with one, nothing irreversible
   happens before validation (sec-05).
4. **Held windows leave the restart image and nothing else** (sec-04, DEC-304).
5. **The rows the commitment ledger left to audit**: boundary rows, and fork code
   facts no test shows.
6. **Canon still tells the truth**: ASM-007 was invalidated during the slice, and
   the specs that own claims, adoption and the facade predate it.
7. **Scope**: what conformance calls undeclared or undelivered, and whether each
   deferral has an owner.

## Synthesis

SL-052 does what it set out to do. `spawn` with a keyword tags the window its
command opens, and `KEY=VALUE` names that window later. The user has tried the
bindings built on the tags and accepted them. No blocker was found, and no fault in the code's behaviour. The
findings are about text that has fallen behind: specs, decisions, design, guide.

**One route through it.** `spawn` (`src/session/session.lisp`) validates, registers
a token with river, launches, then makes a claim, all in one call on the window
manager's thread. A new window that the claim's test does not accept is held:
adopted, hidden, in no context, with a timer that asks for a manage sequence at the
deadline (`place-new-window` and `hold-window`, `src/wm/claims.lisp`). When river
forwards the activation, `bind-activations` ties the claim to the window, and
`release-held-window` tags and places it. The river test
`activation-places-a-held-window-in-the-spawns-context` shows the whole path;
`a-held-window-is-not-released-when-its-wake-asks-for-nothing` is the control that
shows the wake is what ends a hold.

**Evidence, 2026-12-24.**

| check | result |
|---|---|
| `just gate` | green before and after the audit's edits, 0 lint warnings |
| `just integration` | 220 tests, 1637 checks, 0 failed, about 16 s of a 25 s budget; run before and after the edits, except the last docstring rewrap |
| `just perturb` (POL-002) | all pass, run before the docstring edits |
| `doctrine slice verify-vt 52` | every VT criterion passes |
| commitment ledger | all 303 quotes still occur in the design |
| VA criteria | PHASE-04/VA-1, PHASE-09/VA-2 and PHASE-10/VA-1 read and met; PHASE-08/VA-1's output is in notes.md, not re-run |
| VH criteria | the user's reply is in notes.md, PHASE-10 handoff |

**Rows the commitment ledger left to audit.** The fork code facts were checked by
reading `river/ActivationManager.zig` and `Server.zig` at `activation-3`: expiry and
its failure order, the active-client rule, the empty and duplicate token checks, the
blocklist, the patch size, and the comment that names orrery's constant. All match but
one comment (F-8). The boundary rows hold: no rules, placement keywords, pad holds or
returned claim key were added.

**By reading, no defect.** An activation for a window orrery has already destroyed
arrives with no window, is recorded, and is dropped by the next release step. A held
window's fullscreen or maximise request only sets a flag, so it survives to placement.

**Standing risks, accepted.**

- While a token claim that never matched is pending (10 s by default), each new
  window it could hold appears up to 0.5 s late. `:app-id` narrows this, and the
  user's config uses it.
- A client that activates before its first configure and does not descend from the
  spawn stays untagged (IMP-232).
- pid reuse can mis-tag within a claim's lifetime (DEC-457).
- The river fork is kept for good, behind one seam (DEC-452).
- Tagged Emacs frames outlive their purpose (IMP-235, raised by the user at
  acceptance).

This was a self-audit: the same agent raised and answered.

## Reconciliation Brief

### Per-slice (direct edit)

- design.md sec-02, "The protocol" (F-3): replace "Clients that honour a token send
  it only after their window has mapped" with what was seen. Emacs activates after
  mapping. foot activates before its first configure (EVD-004), so its activation is
  dropped, and pid descent recognises it instead. IMP-232 owns the early case.
- design.md sec-07, "Assumption to validate" (F-3): ASM-007 was invalidated on
  2026-12-24, with the Emacs witness (PHASE-10/VH-1) and EVD-004.
- slice-052.md § Risks (F-3): the ASM-007 item, likewise.
- design.md sec-04, `:drop` and § Settlement (F-4): add the exception. A held
  placement that signals after the window reached its context is dropped next
  sequence, and its claim goes without its callback.
- Selector registry (F-5), the load-bearing change: `doctrine slice selector add`
  with intent `design-target` for README.md, docs/control-socket.md, docs/layout.md,
  src/commands/queries.lisp, src/model/handoff.lisp, src/session/saver.lisp,
  src/wm/context.lisp, vendor/README.md, and
  vendor/cl-wayland-client/{core,generator,protocol}.lisp. Mirror them in design.md
  sec-07's impact table.
- design.md sec-04 and sec-07 (F-5): the wake's thunk runs in `call-contained`;
  `place-adopted` is the one normal placement; `admit-claimed-window` takes the WM
  first; `seconds-after` is the one time conversion; the activation proxy is class
  `:e1`.
- design.md sec-07 § Governance to reconcile (F-1): name the specs below.
- commitment-ledger.toml: C-295 to C-300, note where each landed.

### Governance/spec (REV)

- SPEC-003 § Window claims (F-1): box optional, and placement without one; attributes
  written before placement; tokens, holds, the release step and the wake; matching at
  adoption or by activation; staleness when the bound window closed; settlement on
  placement. Also § Minimising (a held window keeps its request), orphans (a held
  window is one), § Source boundaries (claims.lisp also writes `wm-holds` and
  `wm-activations`), and the concern "A claimed window bypasses placement" (only with
  a box). Cite DEC-451, DEC-453 and DEC-458.
- REQ-052, SPEC-003 FR-005 (F-1): title, statement and criteria, for a claim without a
  box, a match by activation, and a bound window that closes.
- SPEC-001 (F-1): § Manage sequence step 2 (release step, optional float); the
  hold's timer beside the ticker as a second self-wake; § Startup and shutdown (the
  optional activation global, spawn's keywords, DEC-452 and DEC-455); § Control
  interface (`KEY=VALUE`, one match or refused, DEC-456).
- SPEC-004 (F-1): a window pending a hold is in the snapshot but not in the file, and
  is adopted as new after a restart; holds and activations are not saved, and an
  install drops them.
- REQ-020, PRD-001 FR-020 (F-2): a criterion for targeting a window by attribute.
- PRD-002, "designator" (F-1): add `KEY=VALUE`, for windows.

### Records and lists (not by REV)

- SPEC-005 facade list (F-1): add `windows-with-attribute` and `*activation-wait*`.
  Its own rule allows a direct edit.
- DEC-287, DEC-178, DEC-100, DEC-336 (F-2): dated amendments, as design sec-07 says
  for each.
- IMP-084 (F-2): note that the window designator and `windows-with-attribute` now
  read attributes.
- IMP-228: resolve at close.

## Reconciliation Outcome

2026-12-25. The user agreed to the drafts ("yes"). Every brief item is resolved
except IMP-228, which `/close` resolves.

### Direct edits applied

- design.md sec-02 and sec-07, slice-052.md § Risks: ASM-007 is invalidated; what
  Emacs and foot do; IMP-232 owns the early case (F-3).
- design.md sec-04: the claim that goes without its callback (F-4).
- Selector registry: the eleven paths added. Conformance now shows only notes.md
  undeclared and flake.nix undelivered, both explained in F-5.
- design.md sec-04 and sec-07: the contained wake, `place-adopted`, `seconds-after`,
  the proxy's class, the impact table (F-5). The table also moves
  `admit-claimed-window`, `mint-activation-token` and `window-activation-requested`
  from the `wm.lisp` row to `claims.lisp`, where they are. The brief did not list that.
- design.md sec-07 § Governance to reconcile names the specs (F-1).
- commitment-ledger.toml: C-295 to C-300 say where each landed (F-2).
- SPEC-005's facade list (F-1).
- Dated notes on DEC-287, DEC-178, DEC-100, DEC-336 and IMP-084 (F-2).

### REVs completed

- REV-060 (`reconcile-sl-052`): SPEC-003, SPEC-001, SPEC-004, REQ-052, REQ-020 and
  PRD-002 (F-1, F-2). Rationale in revision-060.md.

### No reconcile write

- F-6, F-7: fixed during the audit. F-8: follow-up, in IMP-232.
