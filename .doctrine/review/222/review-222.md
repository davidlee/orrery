# Review RV-222 — reconciliation of SL-035

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Mode: conformance. Subject: SL-035's source as it stands on `main`'s line, `798089f9..c7ef5cfc` less the commits of other
sessions, read and run in the primary tree. No dispatch. The auditor wrote none of the code; one agent drives both roles.

Lines of attack:

- The source diff against design sections 2 to 5, clause by clause: the filter and its one reader, the departures, the drag
  rules, the first and second calls of each command, the codec.
- The plan's criteria: VT by `verify-vt`, VA by running the suites again and reading the diff, VH-1 by the user's report.
- Whether the recorded closing runs are of the final tree.
- `slice conformance`, the recorded deltas, and the commitment ledger's deferred and weak rows.
- Which specs, requirements and decisions the change makes untrue, beyond the list in the design.

Invariants: hiding a tier removes no window from its cell or its stored plan; one filter decides what every reader sees;
no mover writes visibility; a pad's own flag and the pad position cannot disagree; no keys in `src`.

## Synthesis

SL-035 does what its design says. Each tier above the tiles can be hidden, shown and asked about, and a restart keeps the
choice. This audit found no defect in the behaviour. What remains is text: specs, requirements and decisions that still
describe the pad as the only thing that can be hidden.

**Route through the code.** `hide-tier` (`src/commands/tiers.lisp`) calls `(setf tier-shown-p)` (`src/wm/context.lisp`),
which writes the context's `floats-shown-p` inside `with-departures`. `cell-layers` answers `context-shown-layers`, less
`:floating`, and nothing else reads the filter. Tiers, ownership, drawing, the hit test and focus all go through
`cell-layers`, so they agree. `settle-drags` (`src/wm/drag.lisp`) then ends a drag whose cell no longer owns its window.
A command that puts a window in view makes its move first and calls `reveal-float` or `show-tier` second.

**Evidence**, run in this audit on the final source, each in a fresh `nix develop`: gate 19422 checks, 0 failed, lint 0;
integration 186 tests, 1217 checks, 0 failed; perturb `all: pass` (POL-002). Every VT passes. Conformance has 0 undelivered.
The runs recorded in PHASE-06 were of an earlier tree (F-4) and are replaced by these. The tests that bear most on the
behaviour above are `a-hidden-tier-gives-no-tier-and-keeps-its-windows`, `hiding-the-floats-leaves-a-swap-running`,
`each-first-call-alone-shows-no-tier` and, against river, `hidden-pins-stay-hidden-across-a-restart`.

**VH-1 and EX-4.** The user reported "VH - all pass" on build `89f37ecc`, and retired the config's own `pin` and `unpin`.
The restart was made without CHR-042, so the arrangement of that day was lost and rebuilt by hand (F-7).

**Accepted.** A window switch that previews a window moved into a hidden tier goes on or ends, depending on the command: the
user's ruling on RV-218 F-1, kept in IMP-174. A running switch still offers a window whose tier was hidden after it began:
IMP-172. Neither loses a window.

**Remaining risk.** The drag rules rest on tests over a WM without river, where the order of events is the test's. The
user's live check covers a drag, a swap and a resize with the floats hidden, not pins shown during one.

**Limits of this audit.** The phase reviews' negative controls were read, not repeated.

## Reconciliation Brief

### Per-slice (direct edit)

Edit `design.md` by hand. Do not run `design materialise`: the locked run lacks these edits and section 3's (RV-216 F-3).

- **F-2, `design.md` § Key tests**, the `drag-target` line: the target is read in the plan it is given, the cell's stored one,
  and not in the grab's. It answers the tile under a float of that plan, and nothing where a tier above has a float.
- **F-2, `design.md` § Reconcile owes**: the chore to move the live restart file is spent (CHR-042, obsolete). Add what F-1 adds.
- **F-3, the selector registry** (this is what `slice conformance` reads): `doctrine slice selector add 035 --intent
  design-target src/model/chrome.lisp docs/architecture.md docs/session.md`. `chrome.lisp` is `scope-relevant` today. Mirror
  them as rows of § Code impact (F-2): `swap-outlines` and `desired-chrome` take the plan; the table of files; format 6.
  The undeclared paths that then remain are other sessions'.
- **F-5, `commitment-ledger.toml`**: retire C-103 with an intent variance (basis: the user's ruling on RV-216 F-3,
  2026-12-16) and add its successor with section 3's present words. Do the same for each row whose quote F-2's edits
  change, and stamp the fingerprints again.

### Governance/spec (REV)

All from F-1.

- **SPEC-001**, Queries: `tiers` (`tier`, `shown`), one item a tier, bottom to top; its line ends in no `@id`.
- **SPEC-003**:
  - "An overlay draws floats only": `context-layers` says which layers a role has; `context-shown-layers` what is drawn now;
  - § Shown cells: the pinned cell stays in the stack while the pins are hidden and gives no tier (DEC-315);
    `wm-rendered-layers`, compared with `shown-layers`, in place of `wm-rendered-cells`;
  - § Tiers: `cell-tiers` reads `cell-layers`; a hidden tier is absent, its windows unowned and hidden by the render rule, and
    the stored plan keeps them (REQ-038). The flag: one a context, its own floats' (DEC-317); a pad's is always true;
  - the primitives `tier-shown-p`, its setter and `reveal-float`, and that a tier's name is not a `tier` value;
  - § Focus across tiers, Focusing a window: in a hidden tier (DEC-322), a hidden pad's still refused;
  - Departures and Pad departures: the two rules run on every visibility write, shown or hidden, under the names
    `with-departures`, `capture-departures`, `settle-departures`, `departed-cell-p`; the same names in § Concerns;
  - commands: the tier commands and the three stand-ins (DEC-320); `pin`, `unpin`; each a move, then a show (DEC-319);
    `hide-pad` as `(hide-tier :pad)`; `send-to-overlay` shared by `pin-window` and `send-to-pad`;
  - § Open questions: "Pin commands (IMP-155)" is closed. Anchor `src/commands/tiers.lisp` in `spec-003.toml`, and add
    `t/tier-visibility.lisp` to the evidence table.
- **SPEC-004**: format 6 in the header example, § Format and the history ("6 when a context gained `:floats-shown`, SL-035");
  `:floats-shown` after `:visited` in CONTEXT; a pad with it false is refused; a demoted overlay shows its floats.
- **SPEC-005**: `tier-shown-p` and `reveal-float` in the "Contexts, pads, claims" row, which needs no revision. § Commands: the tiers
  are a second case of DEC-243. § Concerns: the config no longer has its own `pin` and `unpin`; IMP-155 is done.
- **SPEC-006**, § Pointer drags, Liveness and Ending: the cell must own the window; the history compared is that of the dragged
  tree's tiles; a zoomed float drawn over the tiles ends a resize and a swap; a swap's target is read in the plan last drawn.
- **REQ-048**, description and criterion 2: a context whose floats are hidden gives no floats tier.
- **REQ-050**, title, description and criteria 3 and 5: every visibility write, not pad operations alone.
- **REQ-054**: the flag among what a context brings back. **REQ-055**: the demotion's floats, and the pad saved hidden.
- **REQ-068**, criterion 2: hiding the drag's tier; criterion 3: the tiles' history, a zoomed float, and the camera for a swap
  alone (that last from ISS-045).
- **Notes on records**: DEC-246 (the drawn fact is `wm-rendered-layers`); DEC-284 (its rules run on every visibility write);
  QUE-009 (a float's zoom drawn over the tiles ends a tile's drag); IMP-019 has its note already.

At `/close`: IMP-127 and IMP-155 are resolved by this slice.

## Reconciliation Outcome

2026-12-16. Every item of the brief is written or accounted for. The user approved REV-040 and the direct edits ("yes"),
having been shown what each changes. No requirement's status moved.

### Direct edits applied

- **F-2**, `design.md` § Key tests: `drag-target` reads the cell's stored plan. § Code impact: rows for `chrome.lisp`,
  `docs/architecture.md` and `docs/session.md`. § Reconcile owes: SPEC-006, the five requirements and DEC-246 added, and the
  restart-file chore replaced by a line that says it is not owed. Edited by hand; `design materialise` was not run.
- **F-3**: three selectors, `design-target`. `slice conformance`: 0 undelivered; outside `.doctrine`, the undeclared paths
  are `QUOTIENT-META.md`, `justfile` and `scripts/time-tests.lisp`, all other sessions'.
- **F-5**, `commitment-ledger.toml`: C-103 retired for C-280, C-239 for C-281, C-276 withdrawn; C-282 to C-286 added for the
  new design text; C-268 to C-275 marked satisfied; the fingerprints of sections 3 and 6 stamped again. Every governing
  quote from the design is in `design.md`.
- **F-1**, SPEC-005 § The exports, without a revision, as that spec allows: `tier-shown-p` and `reveal-float`. Beyond the
  brief: `pin-window`, `transfer-window` and `toggle-selection-floating`.

### REVs completed

- REV-040 (`reconcile-sl-035`): done. SPEC-001, SPEC-003, SPEC-004, SPEC-005, SPEC-006, REQ-048, REQ-050, REQ-054, REQ-055
  and REQ-068 (F-1). It holds each passage before and after. Beyond the brief: REQ-050 criterion 1; SPEC-003's departures
  list and its statement on reachable windows that are not drawn; "pad" dropped from the departure rules' name in SPEC-004
  and SPEC-006.

### Records noted

- DEC-246, DEC-284, QUE-009 (F-1). IMP-019 had its note.

### No write needed

- F-4 and F-6: fixed at audit. F-7: tolerated.

Left for `/close`: IMP-127 and IMP-155.
