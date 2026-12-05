# Notes SL-010: Contexts: named task workspaces; a window attaches to several

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-05 · design, reviewing (run revision 45; RV-040: 7 findings answered, awaiting the raiser)

### Produced

- Decisions: DEC-091, DEC-093, DEC-094, DEC-095, DEC-096, DEC-097, DEC-098,
  DEC-099, DEC-100, DEC-101, DEC-102, DEC-103, DEC-104, DEC-105.
- Backlog: IMP-049, IMP-050, IDE-011, IDE-012, IDE-013. Fulfils IMP-003, IMP-025.
- Scope amended (`slice-010.md`). Design sections sec-01 to sec-10 drafted
  and materialised; none reviewed. 13 design-target selectors recorded.

### Learned

- DEC-104 amends DEC-096, DEC-097, DEC-099, DEC-101, DEC-102, DEC-103: read
  it with them.
- river: `hide` is idempotent and hides decorations; `clear_focus` exists
  (protocol XML). `send-focus` sends nothing on a nil focus today.
- `t/fixtures/requests.lisp` (`requests-sent`) is the request seam ADR-003
  said was missing.
- SL-007 has landed: `reorder-window` and `*new-window-policy*` are in the
  code. SL-009 is not built; the design relies on its locked design.
- The seat focus readers are called with a seat alone at about 15 sites in
  `src/` and 115 in `t/`; the design gives each a cell argument.

### Open

- PRD-001 OQ-1 (IDE-013). QUE-002 (picker, pull-attach by key).
- REQ-023 timing with chrome churn: unmeasured (DEC-102).
- Drafting choices no decision covers, listed in the design's last section
  for review: `equal` as the one fixed MRU comparison (DEC-095's consequence
  says "take a test or key"); a nil name removes a name.
- Drafting choices within the decisions, also for review: the pending switch
  holds occurrences, so `leave-mode` needs no cell; the L2 names
  `attach-to-context`, `detach-from-context`, `move-to-context`,
  `remove-context`, `name-context` (the L5 commands own DEC-103's names).
- Review stage runbook: review.scope, review.selectors, review.passes; the
  user's section reviews, review disposition and acceptance.

## Design triage (2026-12-05, exploring)

Design run `dr-01a24531-88af-7a20-b1c1-5310837b7339`. The map: `doctrine design tree SL-010`.

### Constraining governance

- ADR-005: cell matrix; a window at most once per cell; one current context,
  read through one accessor; a window in no cell stays alive.
- ADR-004 §5, §6: focus memory derived from history; the applier reads the
  stored plan only. Tension with switching: see inq-2.
- ADR-003: decisions pure in L1, L2 thin. Its revisit trigger fires here:
  "reassess the strict functional core when IMP-003 starts" (inq-11).
- PRD-001 invariants: every window reachable (a context, a scratchpad, or an
  explicit "show orphaned windows" command); no client closed unasked; one
  context current. REQ-006/007/008 acceptance; REQ-023 (switch in 50 ms p95).
- POL-001: zero warnings.
- SL-009's accepted decisions, read as inputs: DEC-084 (ids stamped by
  edit-tree), DEC-085 (one WM-owned minter, one namespace), DEC-086 (lookup
  derived, no registry), DEC-087 (mechanical container identity), DEC-088
  (bar key is the container id; a context switch destroys and creates bars).

### Evidence, not canon

- RFC-001 (open): recs. 1-3 are design inputs (child as occurrence record,
  minted context ids, the closed operation set).
- `research/research.md`: load-bear its ✓ rows only (X1 render cannot hide a
  cell it does not draw; X2 reap reaches one cell; X3 argen keeps focus order
  per cell; X4 OQ-2's governed escape hatch).

### Open questions (inquiry nodes)

- inq-1 context model and where it lives; inq-2 switching and hiding;
  inq-3 focus history scope; inq-4 memberships and the operation set;
  inq-5 OQ-2 close; inq-6 naming; inq-7 borrow; inq-8 per-occurrence state;
  inq-9 window lifecycle across cells; inq-10 commands and bindings;
  inq-11 verification and ADR-003's trigger; inq-12 coupling with SL-009 and
  SL-008, reconcile-time revisions.

### Risks

- Per-window against per-membership state sorted wrongly (ADR-005 § Negative).
  argen's instance: visibility kept on the window, so a shared window is
  hidden by another context's close.
- SL-009 is still in design (inq-4, inq-6, inq-7 open there); SL-008 and
  SL-007 change `seat-stored-history`, the selection and the test WM before
  this slice's code starts.
- No text entry exists; naming may pull in a prompt or wait on QUE-002.

### Assumptions

- One output: (seat, cell) and (seat, context) history scopes coincide until
  IMP-004.
- river's show/hide is enough to hide a non-current window.
- A new window joins the current context only.

## Inputs from docs/GLIVER-VS-ARGEN.md (user-supplied digest, 2026-12-05)

Evidence, not canon; ADR-005 and RFC-001 already cite the note. Sections that
bear: §5.1, §5.4, §5.11, §7.3, §8 (QUE-002, OQ-2, OQ-4). Carried into the
inquiries:

- inq-2: hide/show is a render operation derived from the plan, never state
  on the window (§5.11). Checked in argen: layout visibility is on the
  occurrence (`ContextWindow.zig:27`), but `hideAll` writes a render intent on
  the Window for a whole outgoing context (`ContextOutput.zig:521-527`); that
  per-window write is what hides a shared window. The digest and
  research.md's pitfall row each state half of this.
- inq-4 / inq-5: the reachability mechanism for a window in no context is
  unbuilt and unrequired (PRD-001 §4 invariant, §6 "reported to the user"; no
  REQ, backlog item or code). If this slice creates the detached state it
  must ship a testable way back (a command), or escalate. Policy for OQ-2 is
  separate from that mechanism.
- inq-6: argen's split as a v1 default: switch by name through a picker over
  the existing list; create and rename from Lisp only.
- inq-8: argen keeps mode, layout_index, label_group and floating_rect on the
  occurrence; wrongly sorted state is silent and the property suite cannot
  see it: a reason to decide now.
- Follow-up, not designed here: session-scoped ids do not survive a restart
  (PRD-001 OQ-3; DEC-085).
- Superseded: the note's §8 "one stored rectangle per window as cache"
  (ADR-004).

## Inquiry notes

- 2026-12-05, user: `attach-orphans` (DEC-096) discharges the PRD-001
  invariant at `spec-001.md:118` (every window reachable "in some context, as
  a scratchpad, or by an explicit 'show orphaned windows' command"). Record
  the coverage at audit; the property test is its verifier.

## Coupling and reconcile-time revisions (inq-12, confirmed 2026-12-05)

Relied on from SL-009 (design locked): one WM minter and namespace (DEC-085);
`make-cell` needs a minter and stamps its root; lookup without a registry
(DEC-086); a bar's key is its container id (DEC-088).

Not yet implemented, named in their final form: SL-008's selection validity
(DEC-083; unchanged, eq on the seat's full stored list); SL-007 PHASE-10's
stepped test WM; SL-007's rename `*new-window-position*` → `*new-window-policy*`.

Revise at reconcile:

- ADR-004 §6: the applier reads the plan and the live window list (DEC-094).
- ADR-003 § Negative: the sentence on whole-WM simulation tests (DEC-102).
- PRD-001: OQ-2 answered (DEC-098); REQ-006 "create" and "returns to the
  context current before the last switch" (DEC-099, the inq-15 decision);
  REQ-007 "from another context" (DEC-103); §7 "against headless river".
- DEC-008's note; SPEC-002 glossary "focus history: one per seat" (DEC-095).
- SPEC-001, SPEC-002, CPT-001: "one cell today" wording.
- RFC-001 rec. 1: DEC-100's wording.

Governance accepted during the design: POL-002, STD-001, STD-002, STD-003.

## Drafting proposals (superseded 2026-12-05)

The first author's tier-4 proposals were weighed while drafting sec-03 to
sec-10. The design is the current account; where it differs (the pending
switch over occurrences, `equal` as the fixed comparison, `tidy-sequence` in
`lists.lisp`, the L2 operation names) the design holds.

## Further review (2026-12-05, after RV-040's repairs)

RV-040's pass is stale: the repairs to its seven findings changed seven
sections after it concluded. One further pass is needed: the raiser
re-verifies and concludes RV-040 again. It would probe:

- F-1, F-2 (blockers): the context and window eligibility gates. Can any
  retained designator or explicit window argument still reach a removed cell
  or a window whose proxies are destroyed?
- F-3: render's live contract. Does a dead window stay out of every render
  path, not only the hide loop?
- F-4: a secondary seat's attach. Can it focus a window the primary seat's
  plan hides?
- F-6: shared-window rings under the chrome applier.
- F-7, DEC-105: last-context reaches only visited contexts that still exist.

F-5 (routed control) stays answered past the lock; its criterion goes onto a
phase at /plan and is verified after `slice phases`.

No pass beyond RV-040's re-verification is planned. The slice scope was
reconciled with DEC-104 and DEC-105 in the same sitting.
