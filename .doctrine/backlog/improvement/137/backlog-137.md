# IMP-137: Inner gap in nested containers: a setting for all depths or top level only

Raised by the user, 2026-12-11, from ISS-035.

A config setting for whether `:inner-gap` applies between windows nested within
a container, or only at the top level. Today every window leaf takes its gap
share, at any depth.

Inferred, to confirm at design: "top level" means between the root's children,
so windows inside a nested container would abut. They would then rely on the
shared-line border rules of ISS-035. The default is not stated.

## Open

- If nested gaps are explicitly on, should an accordion inside a container
  respect the inner gap? (Folded strips take no gap today.)

## Built as a prototype (2026-12-11, `1e1d7f11`, under ISS-035)

`:nested-gap`, a style slot: the inner gap between the children of a nested
container, at any depth; nil, the default, is `:inner-gap`. The user agreed
that "nested" means any container but the root, so at 0 a split inside a
top-level tab has no gaps. A nested container's windows fill its box whatever
the gap. The accordion question is settled: it is always one flush stack.

SPEC-002 now describes it (REV-030, DEC-249).
