# Review RV-172 — reconciliation of SL-030

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Mode: conformance. Surface: main copy (jj), not dispatched; source tip
`bc249bfd`, harvest `70254bdc`. Self-audit, both roles by `--as`.

Lines of attack:

- Does the code match `design.md` (locked, `dr-01a271d0` rev 82)? Read in
  particular for drift the run declared: the 2026-12-15 user rulings and every
  "deferred" / "design text owed" line in `notes.md` § Autonomy log.
- Commitment ledger: every governing row satisfied, deferred to reconcile, or
  carrying a variance; changes of intent recorded as `intent` variances.
- Path conformance (`slice conformance 30`): registry completeness against
  `git diff def8e48b..bc249bfd`, then each undeclared / undelivered path.
- Evidence on the final tree: `just gate`, `just integration`, `just perturb`
  (POL-002), `slice verify-vt 30`, `doctrine check gate`.
- Deferred review items (RV-165 F-6, RV-170 F-4) and the open user VHs.

Invariants: POL-001 (zero warnings), POL-002 (perturb green), STD-001 (no
test reads the user's config), STD-003 (shared test support in `t/fixtures/`).

## Synthesis

SL-030 delivers what its design promised, plus four behaviours the user ruled
on 2026-12-15 after lock. All nine phases are complete. On the final tree
(`3a08e5ba`): `just gate` 15644/15644, lint 0 (POL-001); `just integration`
1142/1142; `just perturb` all pass (POL-002); `slice verify-vt 30` passes
every VT; `doctrine check gate` green.

The selector delta registry is complete: its recorded path set equals `git diff
def8e48b..bc249bfd` outside `.doctrine` (37 paths). Every undeclared path is
named in the design's code-impact table or is test support recorded per phase.
No scope creep was found. The one undelivered selector, `config/commands.lisp`,
went stale when DEC-289 moved the commands into `src` (F-6).

The main gap is text, not code. The design still states the pre-ruling
behaviour for detach, for a `:match` that signals, for the toggle's retry, and
for where the keyboard goes on unpin (F-1). The commitment ledger has no intent
variances for those rulings (F-2). The design's own § Reconcile owes list is
still unwritten into governance (F-4). One code duplication deferred by RV-170
was fixed here (F-5). `pin`/`unpin` remain in the user's config without tests:
IMP-155 (F-8).

Standing risks:
- User verification is open for five phases (F-7). PHASE-07's EX-5 held when
  checked unattended (grim pixel sampling), and ASM-006 holds for foot only.
- A pad app whose app id changes after its first commit (XWayland class
  clearing, per ASM-006's evidence) gets a late match, not a lost one, if the
  claim re-matches. Only the user's real launchers can prove this.

Tradeoffs accepted earlier in the run and confirmed here: RV-160 F-3/F-9/F-10,
RV-167 F-12/F-13, RV-168 F-2, RV-169 F-5, RV-171 F-7 (all tolerated with
reasons on their ledgers).

## Reconciliation Brief

### Per-slice (direct edit)

- F-1 — `design.md`:
  - pad-operations list: direct `detach-window` from a pad is not a pad
    operation and runs no DEC-284 departures (RV-164 F-5 ruling).
  - § The claim / § Adoption with claims (~l. 570, 608): a claim `:match` that
    signals counts as no match, reported via `call-guarded` naming the claim's
    context; the claim stays pending and expires normally (RV-167 F-2 (a)).
  - § Commands: table row `toggle-show-pad` (l. 861), "the toggle is exactly
    `hide-pad` or `show-pad`" (l. 871-872), flowchart (l. 878) and key test
    (l. 1083). When NAME is the shown pad and is empty, defined and has no
    pending claim, toggle shows (relaunches) instead of hiding (RV-167 F-3 (b),
    `pad-relaunchable-p`).
  - § Command helpers table and the same-overlay paragraph (~l. 480-487):
    `with-overlay-focus` returns the keyboard when the window's showing cell is
    the same overlay cell or not an overlay cell. It follows the window into
    the base, never into another overlay (unpin-keyboard ruling, amend).
- F-2 — `commitment-ledger.toml`: append `intent` variances (basis: notes.md §
  User rulings, 2026-12-15) for the rows quoting the passages F-1 changes. Then
  refresh after the design edit: re-stamp the fingerprints, and add a row for
  the detach statement.
- F-3 — `design.md` § The claim: `src/wm/claims.lisp` is the only writer of
  `wm-window-claims`. PHASE-04 EX-1 stays as written (immutable).
- F-4 — `slice-030.md` objective 2: the commands are in `src`, unbound; the
  user's config holds pad definitions and bindings (DEC-289, C-358). Objective
  3: "drawn once, in the topmost tier that holds it; its cell plan keeps it"
  (C-100, C-317).
- F-6 — selector registry (load-bearing; `doctrine slice selector`):
  - `rm config/commands.lisp`.
  - `add` design-target: `src/commands/pads.lisp`,
    `scripts/perturb-defaults.lisp`, `t/layers.lisp`, `t/pads-headless.lisp`.
  - `add` design-target, noted as test support: `t/commands.lisp`,
    `t/drag-session.lisp`, `t/fixtures/chrome.lisp`, `t/fixtures/plans.lisp`,
    `t/fixtures/requests.lisp`, `t/fixtures/restore.lisp`,
    `t/fixtures/config-homes/pads/orrery/init.lisp`, `t/headless.lisp`,
    `t/plan.lisp`, `t/shutdown.lisp`, `t/style.lisp`.
  - Mirror: add the test-support rows to the `design.md` § Code impact table.

### Governance/spec (REV)

- F-4 — RFC-003: §6 reworded to "drawn once, in the topmost tier that holds
  it; its cell plan keeps it" (C-317). §2.2: sending does not fill the slot
  (DEC-282). §2.5: summon focus is settled (DEC-283). §7: `toggle-floating` on
  a pad (DEC-278) (C-318).
- F-4 — SPEC-001 and the PRD-002 glossary: the stack has a pad tier (C-319).
- F-4 — DEC-263: record the pad departures (DEC-284); a note is already
  appended (C-320). Confirm, or complete it.
- F-4 — REQ-038 / PRD-001: check their wording against "one entry per
  occurrence holds for the cell plan" (design l. 316). Write a REV only if the
  wording contradicts it.

## Reconciliation Outcome

### Direct edits applied (user agreed 2026-12-15)

- `design.md` (F-1): § Every pad operation is a departure (detach is not a pad
  operation); § Adoption with claims step 1 (a predicate that signals is no
  match); § Command helpers row and paragraph (the keyboard follows into the
  base); § The four commands row, paragraph and flowchart (one-press relaunch).
- `design.md` (F-3): § The claim names `src/wm/claims.lisp` as the only writer.
- `design.md` (F-6 mirror): § Code impact gains a test-support row.
- `slice-030.md` (F-1, F-4): objective 2 (commands in `src`, DEC-289; toggle
  relaunch) and objective 4 (focus follows into the base). Objective 3 already
  had C-100's wording.
- `commitment-ledger.toml` (F-2): intent variances on C-81, C-142, C-152, C-219,
  C-222; successor or new rows C-359..C-364; realisation variances closing the
  deferred C-100, C-317..C-320, C-358. The design run stays locked at rev 82, so
  the `[[extracted]]` fingerprints are unchanged.
- Selector registry (F-6): removed `config/commands.lisp`; added 15
  design-target paths. `slice conformance 30` now shows 37 conformant, 0
  undeclared, 0 undelivered.

### REVs completed

- REV-035 (`reconcile-sl-030`): done. SPEC-001 and the PRD-002 tier entry
  name the pad tier (F-4, C-319). Narrative in `revision-035.md`.

### Landed outside a REV (the REV kind refuses these targets)

- RFC-003 §2.2, §2.5, §6, §7 (F-4; C-100, C-317, C-318). REQ-038 and PRD-001
  were checked against design l. 316; both hold as written, so no REV.
- DEC-263: amendment note for the 2026-12-15 unpin-keyboard ruling and detach
  (C-320 confirmed). This gap was found at reconcile, beyond the brief: DEC-263
  said the ordinary fallback runs on a detach-only unpin. The user agreed the
  wording before it landed.

### Fixed in audit / follow-up

- F-5: fixed in `3a08e5ba`. F-7: the user's VHs passed. F-8: IMP-155.

Reconcile complete; hand off to /close.
