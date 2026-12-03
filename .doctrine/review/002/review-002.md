# Review RV-002 — reconciliation of SL-001

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of SL-001 PHASE-01 (commit 21953e15, primary tree, jj
working copy), against `design.md` (locked rev 28), `plan.toml` EX-1..7 /
VT-1..4 / VA-1..2, DEC-001, DEC-002 and ADR-001.

Lines of attack:

- **Path conformance.** `doctrine slice conformance 1`: 6 undeclared
  (`flake.nix`, 5 doctrine records), 0 undelivered, 6 conformant.
- **Design fidelity.** Every § Discovery mechanism function exists with the
  stated contract: search-root order shared by lookup and index; within-root
  ascending subname order, first definer wins; only `<protocol>` roots count;
  a malformed file signals, naming the file; unknown references signal,
  naming the interface; no self-dependency; `wayland` depends on nothing.
- **Design claims against observed behaviour.** "Load order and symbol
  visibility both follow" from the dependency list.
- **Verification.** Tests named in § Verification exist and pass; red was
  observed; `just test` / `just lint` / `just integration`; `doctrine check gate`.
- **Governance.** DEC-001 (`orrery:` marks, README listing); ADR-001
  (nothing generated checked in; XML from the dev shell).
- **Boundary.** `codegen.lisp`, `asdf-generated-system/` and `src/` untouched.

## Synthesis

SL-001 delivers what the design specifies. `generator.lisp` has every function
in § Discovery mechanism with the stated contracts, and each change is marked
`orrery:` (DEC-001). `vendor/README.md` lists the change. Nothing generated is
tracked (ADR-001). `codegen.lisp`, `asdf-generated-system/` and `src/` are
untouched. All EX-1..7 hold: red was observed as test failures on the
unmodified generator, VT-1..4 pass, unit 26/26, integration 4/4, lint 0, and
a fresh generation of xkb-bindings is warning-free.

The audit found no blocker. One stale design statement: the environment
change in `flake.nix` (F-1) goes to reconcile. One test gap (F-4) was closed in
this pass; removing a redundant error wrapper made `interface-index` smaller.

**Standing risks.**
- ISS-002 (F-3): on a cold cache, any extension protocol fails to generate
  unless `com.andrewsoutar.cl-wayland-client` is loaded first. orrery's path
  is safe; an ad-hoc REPL load of one protocol system is not. This predates
  SL-001 but bounds its claim: "load order follows" is true for `load-op`,
  not for `generate-op`.
- `malformed-protocol-xml-signals-naming-file` relies on cxml's own error
  text naming the file. A cxml upgrade that changes this fails that test,
  which is the intent.
- `interface-index` parses every protocol file under every root, at system
  definition and at generate time. That is about 56 ms per call today
  (research); more roots or XML make it grow.
- `doctrine check gate` cannot run until CHR-001 adds `just gate` (F-5).

**Tradeoffs accepted.** Manual `just clean-bindings` instead of making
generation depend on the generator source (user choice, design § Clearing
cached bindings). No cache for the index. Mutual references between protocols
would form an ASDF cycle (none known).

## Reconciliation Brief

### Per-slice (direct edit)
- F-1, selector registry (the change conformance reads):
  `doctrine slice selector add 1 flake.nix --intent design-target` (exact
  flags per `--help`).
- F-1, design.md § Code impact: add a row for `flake.nix`:
  `WAYLAND_PROTOCOL_DIRS` gains `${wayland-protocols}/share/wayland-protocols`,
  so the dev shell provides the wayland-protocols tree directly.
  This mirrors the selector above.
- F-1, design.md § Verification: the discovery tests read wayland-protocols
  (for `xdg_surface`) through `WAYLAND_PROTOCOL_DIRS`, not through the XDG
  symlink farm.

### Governance/spec (REV)
- none.

## Reconciliation Outcome

### Direct edits applied
- Selector registry: `flake.nix` added as `design-target` on SL-001. Conformance
  is now 7 conformant, 0 undelivered, 5 undeclared (the F-2 doctrine records)
  (F-1).
- design.md § Code impact: new `flake.nix` row (F-1).
- design.md § Verification: `WAYLAND_PROTOCOL_DIRS` names the wayland-protocols
  tree, so discovery does not depend on the XDG symlink farm (F-1).

### REVs completed
- none (the brief has no governance/spec items).

### Withdrawn / tolerated / routed elsewhere
- F-2: aligned (doctrine workflow records).
- F-3: follow-up, ISS-002.
- F-4: fix-now, landed in 54fc9d7d.
- F-5: follow-up, CHR-001.

Reconcile pass complete; handoff to /close.
