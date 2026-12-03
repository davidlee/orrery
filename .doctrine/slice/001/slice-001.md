# Generator: cross-protocol dependencies for extension protocols

## Context

orrery generates its Wayland bindings at build time with a vendored, patched
cl-wayland-client (DEC-001). Each protocol XML becomes an ASDF subsystem,
`com.andrewsoutar.cl-wayland-client.protocol/<path under a WAYLAND_PROTOCOL_DIRS entry>`,
defined on demand by `vendor/asdf-generated-system`. The generated package
`:use`s the packages named by `generated-system-dependencies`
(`vendor/cl-wayland-client/generator.lisp`), and that method returns only the
core `.../wayland` protocol.

`river-xkb-bindings-v1` names `river_seat_v1`, which
`river-window-management-v1` defines. Its subsystem therefore lacks both the
load-order dependency and the package `:use` it needs, and it cannot be
generated. Key bindings (IMP-002) need this protocol. This slice delivers
IMP-001.

## Scope & Objectives

- A generated protocol system declares, as ASDF dependencies, the other
  extension protocol systems whose interfaces it references.
- Its generated package `:use`s those systems' packages, so references to
  their interfaces and classes resolve.
- `river-xkb-bindings-v1` generates and compiles cleanly, and its package
  reaches window-management's classes and enum marshallers.
- The patch is marked `orrery:` in source and listed in `vendor/README.md`;
  the matching "Known limits" entry is removed.
- Dependencies are **discovered** from the XML (DEC-002): `interface=`
  attributes and `enum=` dotted prefixes not defined in the file, mapped to
  the protocol that defines them by scanning the protocol search roots.
- A `justfile` task clears the cached generated bindings. ASDF does not
  regenerate them when the generator changes (research, inq-4).

## Non-Goals

- Key bindings themselves, and any use of xkb bindings in `src/` (IMP-002).
- Adding `river-xkb-bindings-v1` to `orrery.asd`'s runtime dependencies,
  unless the test system needs it to exercise the generated bindings.
- Other generator issues, including the uncollected `assert` in
  `define-request`'s typed new_id branch (no test shows a need).
- Merging upstream changes or restructuring the vendored libraries.

## Affected surface

- `vendor/cl-wayland-client/generator.lisp` (`generated-system-dependencies`,
  XML lookup). Research found no `codegen.lisp` or `asdf-generated-system`
  change is needed.
- `justfile` (cache-clearing task)
- `vendor/README.md` (patch list, known limits)
- `t/package.lisp`, `t/generator.lisp`, `orrery.asd` (unit tests; `orrery/tests` loads xkb-bindings)

## Risks, assumptions, open questions

- **Verified (research E1/E2):** interface structs resolve at load time
  through the shared `/INTERFACE` package once the referenced protocol is
  loaded. The gap is the ASDF dependency (load order) and the package `:use`
  (cross-protocol enum marshallers).
- **Risk (low):** symbol conflicts when one generated package `:use`s
  several extension packages. Exported names carry the interface-name
  prefix, and river's interface names are disjoint; UIOP signals a clash
  loudly.
- Discovery scans XML at system-definition time: ~56 ms for all 64 available
  files; deterministic by search-root order.
- Generated code lives in the ASDF output cache and is not regenerated when
  the generator changes; clear it with the new `justfile` task.

## Verification / closure intent

Per `design.md` § Verification:

- Unit tests (no compositor) in `t/generator.lisp`: reference extraction and
  dependency mapping on an XML fixture; discovered dependencies for the river
  protocols; a shared interface name resolves to the stable protocol; the
  xkb-bindings package `:use`s window-management and reaches its
  `river_seat_v1.modifiers` enum marshaller.
- After `just clean-bindings`, a fresh generation of `river-xkb-bindings-v1`
  shows no warnings from its generated file (by eye; `just lint` does not
  count vendored output).
- `just test`, `just lint` (0 warnings), `just integration` pass.
- `vendor/README.md` updated.

## Summary

Teach the vendored generator to give an extension protocol's system the
dependencies and package `:use`s for other extension protocols it references,
proven on `river-xkb-bindings-v1`.

## Follow-Ups

- IMP-002 (key bindings) can start once this closes.
