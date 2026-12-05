# Review RV-041 — reconciliation of SL-008

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Conformance audit of SL-008 (container selection), self-audit: one agent
drives raiser and responder. Surface reviewed: the main line at 04d8090c
(phase commits 66a71bb8, c955c479, b06e3329, 452e831d); the host gate was run
in a clean jj workspace at that commit, since the main working copy holds
another session's uncommitted `src/commands/commands.lisp` change.

Held to: design.md (locked, run rev 52), plan.toml (4 phases), the
commitment ledger, ADR-002/003/004/005, POL-001, POL-002, STD-001..003.

Lines of attack:
1. Code vs design § Representation, § Seat state, § Selection outline:
   resolver rows, raise/lower clamp, step-5 shortening, DEC-064 privacy
   (only selection.lisp reads the struct), stale-plan suppression via
   `plan-tree`, role-by-origin, raise order.
2. `slice conformance`: undeclared / undelivered paths.
3. Evidence: `just gate`, `just integration`, `just style-independence`,
   the full POL-002 perturbation run, `slice verify-vt`, VH-1.
4. Drift the run itself logged (notes § Autonomy log, § Harvest Open):
   EX-9 internal readers vs README, strips' raise order, README beyond
   EX-5, `wm-desired-chrome` seat guard, research.md staleness.
5. Records to reconcile (design § Code impact) and realisation variances
   (commitment ledger C-039/C-142) that design prose does not yet mirror.
6. Upstream review ledgers: RV-036, RV-037 (plan reviews, verified by a
   fresh reviewer during this audit); RV-033 (design pass, unconcluded by the
   user's waiver).


## Reconciliation Brief

### Per-slice (direct edit / registry)
1. **F-1 — selector registry (load-bearing).** `doctrine slice selector add`
   design-target selectors for `scripts/perturb-defaults.lisp` and
   `t/chrome-applier.lisp`, so `slice conformance 8` reads undeclared 0.
   Mirror: two rows in design.md § Code impact (perturbed style gains the
   selection keys, PHASE-04/EX-3; the raise test follows the rename and
   covers strips, PHASE-04/EX-2).
2. **F-2 — design.md § Seat state and commands:** the seat slot is
   `%selection`, read and written through defuns `seat-selection` and
   `(setf seat-selection)` in seat.lisp, as `%focus-history` is (wm.lisp loads
   before seat.lisp; RV-037 F-1; variance C-039/C-142). **§ Code impact,
   packages row:** orrery.model also exports `edit-container` and
   `container-with-rule` (called from orrery.commands), and `plan-tree`; and,
   after F-3, `style-selection-width` / `style-selection-colour` from
   orrery.model and the facade.
3. **F-7 (optional):** `doctrine slice research 8 --restamp`, noting the
   baseline was consumed by the design rather than refreshed.

### Governance/spec (REV)
F-8 — the design's § Records to reconcile, each as a REV against its record:
- DEC-029: "intermediate ancestors stay unreachable by key" superseded in
  part — `select-parent` reaches them; `cycle-root-rule` stays a shortcut.
- DEC-020: note — container-level commands also reach a container through the
  seat selection's resolver; the target type is unchanged (DEC-064).
- DEC-037: "containers have no rings until selection" answered without a ring:
  the selection outline is separate chrome (DEC-077).
- SPEC-002: § Tree edits (`edit-lineage`; container edits through the seat
  selection); and the set-rule row / "Container selection" open question or
  concern, whichever text stands now.
- DEC-077: notes — applier role follows the origin kind, no key-kind branch,
  `window-chrome-p` unchanged, only the raise step changes; stale-plan
  suppression is by resolving in the plan's tree (`plan-tree`), not by entry
  absence.
- DEC-041: note — `desired-chrome` gains a fifth argument, SELECTED.
- DEC-069: note — `eq` admits A→B→A: a restored tree object restores its
  selection.
- DEC-064: note — the clamp lives in raise; the resolver needs none.
- DEC-011 / DEC-030: binding tables gain Super+i (select-parent) and
  Super+Shift+i (select-child) (DEC-080).
- DEC-008: note — the seat selection is per seat; render draws the primary
  seat's (DEC-081).
- DEC-074: correct — `split` edits no tree and moves no focus, so it keeps
  the selection (tested: `split-keeps-the-selection`).
- PRD-002: the four terms of design § Defined terms (DEC-079).
- CPT-005: note — the insertion hint's writer-side clear
  (`cell-remove-windows`) is redundant under a read-time check (IMP-048).

## Synthesis

**Closure story.** SL-008 shipped as designed: the pure seat selection
(`src/model/selection.lisp`), the seat slot and commands, the outline as
pure chrome, and the outline through river. The source read against design
§ Representation, § Seat state and § Selection outline found no behavioural
divergence: the resolver has no clamp; raise clamps; step 5's shortening
matches the collapse table; only selection.lisp reads the struct (the test
file constructs one through the internal constructor, as PHASE-01/VA-1
allows); stale-plan suppression resolves in `plan-tree`; the applier picks
the role by origin kind. Every divergence found is between the code and the
*records* (F-1, F-2, F-8), plus one export inconsistency fixed in this unit
(F-3, the user's decision, 6de45461).

**Closure evidence (final tree, 6de45461; run in a clean jj workspace, since
the main working copy holds another session's uncommitted
`src/commands/commands.lisp`).**
- `just test` 3347/3347; `just lint` 0 warnings (POL-001); `just
  integration` 437/437.
- POL-002, `sbcl --script scripts/perturb-defaults.lisp`, all 11 rows pass:
  rules, new-window-policy, style, entry-policy, resize-step, minimum-share,
  cancel-keys, keymap-root, keymap-switcher, keymap-passthrough,
  keymap-resize-mode.
- `doctrine slice verify-vt SL-008`: all 21 VTs PASS. VH-1 passed by the
  human (95fd0b65).
- `slice conformance 8`: conformant 20, undelivered 0, undeclared 2 (F-1).
- Commitment ledger: 148 proportionate, 2 weak (C-059 bindings — checked by
  VH-1; C-096 close/adopt void — no direct test, adopt needs river; accepted
  at RV-036 F-2), 7 deferred to reconcile (= F-8).
- Upstream ledgers: RV-036, RV-037 verified and concluded by a fresh
  reviewer during this audit; RV-033 stays unconcluded (user waiver).

**Standing risks.**
- A rule's traits redefined at the REPL can leave a stored tree
  non-canonical; step 5 may then lower the selection one level too far
  (design § Representation accepts this; the outline shows it; one Super+i
  repairs it).
- Close and adopt void the selection only through their tree edit and focus
  change; neither has a direct test (C-096).
- QUE-007 (multi-window selection) is open; per-seat outlines would extend
  the `(:selection edge)` key (DEC-081).

**Tradeoffs accepted.** Strips' relative raise order unpinned (F-4: they are
disjoint). research.md left stale (F-7). The no-seat path of
`wm-desired-chrome` is covered by the pure no-focus rule rather than a
WM-level test (F-6).

## Reconciliation Outcome

User agreement: 2026-12-05, reply "agreed" to the drafted passages.

### Direct edits applied
- Selector registry (F-1): `scripts/perturb-defaults.lisp` and
  `t/chrome-applier.lisp` added as design-target; `slice conformance 8` now
  reads conformant 22, undeclared 0, undelivered 0. design.md § Code impact
  gains the two mirror rows.
- design.md (F-2): § Seat state and commands — slot `%selection`, defuns
  `seat-selection` / `(setf seat-selection)` and why (RV-037 F-1); § The
  selection mechanism owner row; § Code impact seat.lisp row and packages row
  (`edit-container`, `container-with-rule`, `plan-tree`,
  `style-selection-width`, `style-selection-colour`).
- Research baseline (F-7): `doctrine slice research 8 --restamp`.

### REVs completed
- REV-009 (`reconcile-sl-008`): done — SPEC-002 § Tree edits (container
  edits through a selection, `container-with-rule`) and § Concerns
  (Container selection settled → Swap across containers, IMP-028); PRD-002
  gains selection, seat selection, selection's window, selection outline,
  and *chrome* names the outline (F-8). The brief's alternative SPEC-002
  target (set-rule row / OQ-1) no longer exists; no-op. Rationale in
  revision-009.md.

### Knowledge records (outside the REV; REV-008 precedent)
- Dated notes appended (F-8): DEC-029 (amended: ancestors reachable by
  select-parent), DEC-020, DEC-037, DEC-077, DEC-041 (signature as built),
  DEC-069 (confirmation), DEC-064, DEC-011 and DEC-030 (Super+i,
  Super+Shift+i), DEC-008, DEC-074 (correction: split keeps the selection),
  CPT-005.

### Withdrawn / tolerated
- F-4, F-6: tolerated, as dispositioned (strip raise order; no-seat path
  covered by the pure rule). F-3: fixed in code before audit closed
  (6de45461). F-5: as dispositioned on the ledger.

Reconcile pass complete — handoff to /close.
