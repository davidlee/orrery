# Notes SL-001: Generator: cross-protocol dependencies for extension protocols

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-03 · done · 54fc9d7d + reconcile/close

### Produced
- Scope, locked design, single-phase plan (PHASE-01): commit 132a586c.
- PHASE-01 implementation: commit 21953e15 (VT-1..4 pass).
- DEC-002: discover cross-protocol dependencies from protocol XML
- RV-001: design review pass, 3 findings fixed
- RV-002: reconciliation audit, 5 findings terminal; F-1 reconciled (selector + design.md)
- Implementation gotcha: plan.md § Notes (symlink trap)

### Learned
- mem.fact.cl-wayland-client.stale-generated-cache: generator edits don't regenerate cached bindings
- mem.fact.lisp.nix-directory-truenames: `directory` leaves a Nix symlink-farm root
- EVD-002: interface pointers resolve across protocols; enums and load order don't
- mem.fact.lisp.subpathname-wild-inferiors: `uiop:subpathname` treats `**` literally
- mem.fact.orrery.agent-shell-dev-env: run just/sbcl via `direnv exec .`
- Rejected as memory (too narrow): `cxml:parse` on a string reads octets; use `cxml:parse-rod`

### Open
- ISS-002: cold-cache generate-op runs before dependencies load (pre-existing)
- CHR-001: add `just gate` so `doctrine check gate` runs

## Design review

- 2026-12-03, pass RV-001 (agent, concluded): 3 findings fixed. F-1 was
  duplicate interface definitions across wayland-protocols files; fixed with
  within-root subname ordering.
- **What a further pass would probe:**
  - ASDF's re-entrant system definition. `interface-index` and XML parsing
    run inside `sysdef-generated-system-search`, while ASDF is already
    finding a system. A parse error there reaches the user as an ASDF
    system-definition error.
  - Whether the `xkb-sees-seat-enum-marshaller` test is a true negative
    control. It must fail on today's generator with a cleared cache (E1
    predicts it will).
  Both are cheap to settle during execution, where the red run observes
  them. A separate adversarial design pass is not needed for a single-file
  vendored patch with no open questions. The user may still ask for one.

## Execution (PHASE-01, 2026-12-03)

- **EN-2 gap, fixed in `flake.nix`.** The current flake shipped no
  wayland-protocols. Research had used a stale zig-era `orrery-dev-tools`
  build (`3jddlxj2…`), which this session's launch environment still points
  at. User chose: add `${wayland-protocols}/share/wayland-protocols` to
  `WAYLAND_PROTOCOL_DIRS`. Run commands via `direnv exec .` (the session's own
  environment has an empty `WAYLAND_PROTOCOL_DIRS`).
- **Red (EX-2, VA-1).** With the cache cleared and the generator unmodified,
  `just test` showed *test failures*, not the E2 unbound-variable error:
  `xkb-bindings-use-window-management` 1 fail and
  `xkb-sees-seat-enum-marshaller` 2 fails (the symbol is unbound and homed in
  the xkb package). ASDF loaded window-management first. The negative control
  holds.
- **Green.** 23/23 unit checks pass. `just integration` passes 4/4.
  `just lint` reports 0 warnings.
- **EX-6 (VA-1).** After `just clean-bindings`, loading `orrery` then
  xkb-bindings compiles the generated xkb file with no warnings or notes.
  With a warm cache, loading xkb-bindings *alone* now succeeds and loads
  window-management first (E2's failure is gone).
- **Design-review probe: sysdef re-entrancy.** `interface-index` and parsing
  run inside `sysdef-generated-system-search` without trouble. An error
  there (seen while the code was incomplete: an empty index) surfaces as an
  unhandled error during system search. The message names the protocol and
  the interface, as designed.
- **Found, pre-existing: ISS-002.** On a cold cache, `generate-op` for any
  extension protocol runs before its dependencies' packages exist. It fails
  unless `com.andrewsoutar.cl-wayland-client` is loaded first. The fix is in
  `asdf-generated-system`, which is outside this slice's boundary. Recorded
  under Known limits in `vendor/README.md`.
- Implementation notes: `uiop:subpathname` does not parse `**` as a wildcard.
  `interface-index` builds its wildcard with `make-pathname :wild-inferiors`.
  `cxml:parse` on a string reads octets; the test fixtures use
  `cxml:parse-rod`.
- ISS-002 id was allocated locally (`DOCTRINE_RESERVATION_FALLBACK=1`): the
  `origin` URL `git+ssh:git@github.com/…` cannot be resolved.
