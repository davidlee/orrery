# Implementation Plan SL-001: Generator: cross-protocol dependencies for extension protocols

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

One phase. The change is a single vendored file (`generator.lisp`), plus a
`justfile` task, a test file and documentation. `design.md` fixes every
function and test. Splitting it would add a phase boundary in the middle of
one red/green cycle and would require a commitment ledger, for no gain in
control.

## Sequencing & Rationale

Inside PHASE-01 the order is set by TDD and by the stale-cache trap:

1. **`just clean-bindings` first.** Without it neither the red run nor the
   green run can be trusted: cached bindings survive generator edits (design
   § Clearing cached bindings).
2. **Red on the loaded-binding tests.** Wire `orrery/tests` to xkb-bindings
   and write the two loaded-binding tests. Clear the cache and observe them
   fail on the unchanged generator. This is the negative control the review
   asked for. The xkb system still loads, as long as window-management is
   loaded first, which `orrery` guarantees.
3. **Pure functions test-first** (fixture tests), then the index and search
   roots, including the stable-first ordering (RV-001 F-1).
4. **Replace the method**, clear the cache, and go green on every test.
5. **Refactor.** Route `generate-from-xml` through `parse-protocol` and remove
   `protocol-dirs-xml-pathname`. Then lint, run the integration tests, check
   a fresh generation by eye, and update `vendor/README.md`.

Step 2 relies on load order: `orrery` loads window-management before
`orrery/tests` loads xkb-bindings. If ASDF orders them otherwise, the red run
fails with the unbound-variable error from research E2 instead of the test
failures. That still counts as red, but the notes must say which failure
was seen.

## Notes

- Commit only on the user's request; the working copy also holds the user's
  doctrine install files (handover).
- **Symlink trap (verified 2026-12-03).** The dev shell's XDG
  `wayland-protocols/` is a Nix symlink farm (`orrery-dev-tools`). A default
  `directory` call returns truenames in the `wayland-protocols-1.50` store
  path, outside the root, which breaks the subname computed relative to the
  root. `interface-index` must list files with `:resolve-symlinks nil`, or
  compute subnames from the unresolved path.
