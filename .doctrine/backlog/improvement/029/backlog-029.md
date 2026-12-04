# IMP-029: Stable container ids: a container keeps its identity across tree edits

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

Trees are immutable values (ADR-004): every edit returns a new tree that
shares what it did not change. A changed container is a new object, so `eq`
identity does not survive an edit, and nothing else names a container.

## Who needs it

- **Chrome (SL-005).** A tab bar is a shell surface owned by one container.
  It must find "its" container again after an edit, or it is destroyed and
  recreated on every edit (gliver's behaviour; IDE-001 prior art).
- **The user has other reasons too** (2026-12-04; not yet stated). Likely
  candidates: a state feed naming containers (IMP-008), container selection
  (IDE-004), external commands targeting a container (QUE-002).

## Shape (unverified)

An id slot on `container`, minted at creation and kept by edits that keep
"the same container" (set-rule, set-param, child changes), dropped on
collapse. The hard part is defining "the same container" for `normalise`'s
collapse and for `tree-group`.

## Origin

SL-005 scoping, 2026-12-04. Sequencing is SL-005's OQ-2.
