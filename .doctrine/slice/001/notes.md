# Notes SL-001: Generator: cross-protocol dependencies for extension protocols

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: <yyyy-mm-dd> · <PHASE-NN | stage> · <head-commit>

### Produced

### Learned

### Open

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
