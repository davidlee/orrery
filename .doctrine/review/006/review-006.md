# Review RV-006 — reconciliation of SL-002

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Mode: conformance. Self-audit (one agent drives raiser and responder).

Surface reviewed: the main line at `zvtozwmz` (4e23d043). This is SL-002
PHASE-01..06 plus the ISS-001 merge (`utlpkzkq`: session gate, abandoned
calls) and the ISS-002 merge (`xryksoyl`). The slice was not dispatched, so
there is no candidate branch. Interactions with ISS-001 count where they
change SL-002's behaviour.

Evidence run 2026-12-04 on that tree: `just test` 374/374, `just
integration` 106/106, `just lint` 0 warnings / 0 layer violations;
`doctrine slice verify-vt 2` reports all 16 VTs PASS; `doctrine slice
conformance 2` reports 0 undelivered, 41 conformant, and 36 undeclared
(all `.doctrine/` bookkeeping: backlog cards, memories, observations,
notes; no source).

Lines of attack:

1. Design drift recorded in notes § Autonomy log (defkeymap target rule,
   NIL-seat guards, commands' thread contract).
2. Candidates carried from PHASE-02 (NIL target; `symbol-value` vs "global
   value").
3. Session lifecycle against design § Changing keymaps from the REPL
   ("with no WM running the symbol is set directly"). ISS-004 and IMP-011
   were handed to this audit by user ruling (2026-12-04, via the ISS-001
   session).
4. ISS-005: SL-002's binding creation in `manage` against a `stop` river
   has already processed.
5. Known verification gaps (DEC-008, headless seat lifecycle) are
   consciously tolerated, not silently dropped.

Invariants held: ADR-002 (WM thread owns state; other threads via the
mailbox), ADR-003 (layers), POL-001 (zero warnings), design § Reconciliation
("only this step creates, enables or destroys binding objects").

## Synthesis

**Closure story.** SL-002 delivered what the locked design asked for. The
source is split into six layer packages plus the facade, and lint enforces
the layers. Keys are parsed in the caller's thread. Keymaps are immutable
values. One reconcile step owns every binding object. A press posts work
that runs in the next manage sequence with `*seat*` bound. Focus is a
per-seat MRU history. Three default keys exist, and VH-1 (the manual check
on a physical keyboard) passed. All 16 VTs pass. On the current main line
(SL-002 plus the ISS-001 and ISS-002 merges), unit 374/374, integration
106/106 and lint 0. Conformance shows no undelivered selector and no
source outside the declared selectors. The 36 undeclared paths are
`.doctrine/` bookkeeping.

The design did not cover the session's edges, and the substantive findings
are there. When river ends the session by itself (F-1), or a `stop` races
binding creation (F-3), or a keymap variable holds the wrong type (F-2), the
behaviour departs from what design § Changing keymaps from the REPL
promises. ISS-001 has already turned the worst case (use of a freed display)
into a clean NOT-RUNNING error. Per the user's ruling of 2026-12-04, the rest
folds into this slice as an appended PHASE-07, with F-4 (NIL target) and the
F-5 docstring.

**Drift weighed and accepted.**
- defkeymap's target rule (PHASE-04 D7): kept. The design gains the rule
  (F-5).
- NIL-seat guards in the commands (PHASE-05 review): consistent with
  "nothing without focus". No finding.
- bind-creates-binding-object starts from an empty root keymap (PHASE-05):
  a test-setup change; the assertion is unchanged. No finding.
- DEC-016 helper leftovers are on the backlog as IMP-013..016, as the
  design asks. No finding.

**Standing risks after PHASE-07.**
- Multi-seat behaviour, including DEC-008, is verified only on pure parts
  (F-9, tolerated).
- The commands' WM-thread contract is documented, not enforced (F-7,
  IMP-017).
- A failing command's warning is hard to read (F-8, IMP-012).
- Stale-fasl flakes after negative-control restores (notes): a test-harness
  annoyance, not product risk.

**How to inspect.**
- The press path: `river-xkb-binding-v1-pressed` (src/river/river.lisp) →
  `press-binding` / `run-target` (src/wm/bindings.lisp) → the next
  `manage` (src/wm/wm.lisp). Tests: t/seat.lisp (press-runs-target-bound-at-press)
  and t/bindings.lisp (bound-key-runs-command, rebind-takes-effect-at-once).
- The lifecycle seam this audit reopens: `run`, `start`, `stop` and
  `call-in-wm` (src/session/session.lisp), and `update-keymap`
  (src/session/keymaps.lisp).
- Cards: `doctrine show ISS-004`, `doctrine show ISS-005`, `doctrine show IMP-011`.

## Reconciliation Brief

### Code (fix-now): append PHASE-07, then phase-plan and execute it

This is not a reconcile surface. `plan.toml` is append-only, so the phase
is added through /plan. Exit needs green unit, integration and lint, plus a
test for each item:
- F-1 (ISS-004): when `run` exits, orrery stops counting as running.
  `update-keymap` reads `*wm*` once and sets the variable directly when not
  running. `start` works after river ended the session. `connect` releases
  what it bound if a later `bind-global` signals.
- F-2 (IMP-011): `update-keymap` refuses to store a non-keymap; the caller
  gets the error and the variable is unchanged.
- F-3 (ISS-005): a `stop` that races binding creation ends the WM thread
  cleanly. The approach is chosen in the phase plan (options on ISS-005).
- F-4: `keymap-bind` rejects a NIL target.
- F-5 / F-6: the `defkeymap` docstring says "an existing NAME"; the
  `target-kind` docstring says "value", not "global value".

### Per-slice (direct edit): design.md, after PHASE-07 lands

- F-1: § Changing keymaps from the REPL. Define "running" (the WM thread
  is still dispatching). State that after river ends the session, a keymap
  change sets the variable directly and `start` works without `stop`.
  Record the connect cleanup. Name ISS-001's NOT-RUNNING / NO-ANSWER
  conditions where `bind` can still signal them.
- F-2: § Changing keymaps from the REPL, last paragraph. Replace "A REPL
  setf of one would still be safe…" with: safe only for a keymap value;
  `update-keymap` checks the type; a `setf` of anything else stops
  reconciliation.
- F-3: § The manage sequence and § Seat lifecycle. State how `stop` is
  ordered against reconcile, as PHASE-07 implements it, and cite river's
  inert-seat behaviour (XkbBindings.zig:57).
- F-4: § Keymaps (DEC-004). "A target is a non-NIL symbol or a function
  object."
- F-5: § Changing keymaps from the REPL, defkeymap bullet. Each binding is
  (KEY TARGET). KEY is evaluated. A symbol TARGET is taken literally; any
  other form is evaluated. For a new NAME, an invalid key leaves NAME bound
  to an empty keymap.
- F-6: § Keymaps (DEC-004). Change "global value" to "value (read through
  symbol-value)".

### Governance/spec (REV)

- None. No ADR, policy or spec changes meaning. ADR-002 is strengthened in
  practice, not changed.

### Backlog (at close)

- ISS-004, ISS-005, IMP-011: resolve, citing PHASE-07 and RV-006.
- IMP-012, IMP-017: stay open (F-8, F-7).

## Reconciliation Outcome

Applied 2026-12-04 after PHASE-07 (f2f16100), with the user's confirmation.

### Code (fix-now)
- PHASE-07 landed F-1..F-4 and the F-5 / F-6 docstrings (f2f16100); notes
  in 43d7d300.

### Direct edits applied (design.md)
- § Keymaps: a target is a non-NIL symbol or a function object; "global
  value" → "value (read through `symbol-value`)"; NIL rejected (F-4, F-6).
- § Changing keymaps from the REPL: `update-keymap` block matches the code;
  "running" defined; direct set on NOT-RUNNING, including after river ends
  the session; `start` without `stop`; NO-ANSWER named (F-1). defkeymap
  binding rule and the new-NAME case (F-5). The `setf` paragraph now says
  safe only for a keymap value (F-2).
- § The manage sequence: fourth ordering rule — `stop` via `end-session` on
  the WM thread, nothing sent after it, river `XkbBindings.zig:57`, in-flight
  events unverified (F-3).
- § Seat lifecycle: inert seats after `stop` (F-3); `connect` cleanup on a
  failed global bind (F-1, placed beside the existing `connect` paragraph).

### REVs completed
- None needed.

### Follow-up / tolerated
- F-7 → IMP-017, F-8 → IMP-012 (stay open). F-9 tolerated (multi-seat
  verified only on pure parts).

Reconcile pass complete — handoff to /close.
