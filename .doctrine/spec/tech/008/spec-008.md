# Shared project registry

## Purpose and load boundary

This is the contract of the independently loadable `orrery/projects` system (`projects/`). It implements the project promotion and integration intent of PRD-003 within the system context in SPEC-007. The registry has its own public Lisp package and can be used without River, the WM packages or the control socket. Orrery's host consumes it under SPEC-001. A separate application can use its own registry handle or share the same handle in one Lisp image. The library runs on SBCL only: its locks are portable (`bordeaux-threads`), but it checks characters with `sb-unicode` and commits a candidate once with `sb-ext:compare-and-swap`.

## Declarations and resolution

Projects have a stable string ID and a lowercase name. The name can be set explicitly, otherwise it derives from the last component of the primary root. The ID defaults to the name and can be supplied explicitly, including the existing positional-ID declaration form. Preserve an explicit ID to keep references stable through a rename. A declaration can carry an optional description and colour, a nullable primary root, additional local roots, an active flag and directly related project IDs. A project may be known independently of its local checkout and active status. Direct related projects are mutual, with each relation declared once or on both ends, and no transitive inference. Consumers own the policy they apply to a relationship.

Normalize local roots lexically and compare them using directory boundaries. Resolution against a captured registry snapshot exposes distinct matching projects ordered by specificity, with declaration order as a deterministic tie break. A convenience query returns the first match. Nested roots are ordinary entries, including beneath another project's primary root. Root lookup is possible even before a checkout exists; check availability at the consuming filesystem boundary.

## Snapshot and export boundary

The declaration environment is library-owned. Record construction and validation produce a complete candidate outside the publication locks. A prepared candidate includes its originating registry, base generation and staged outputs. Installation serializes commits, checks that the candidate's generation still matches, replaces each requested output atomically and publishes an immutable snapshot once the requested replacements succeed. Superseded or discarded candidates leave the registry unchanged. Public readers capture a snapshot and cannot mutate its records. Failed loads retain the prior live snapshot, including its empty initial state. A missing declaration file does not publish or replace exports; an existing empty file requests an empty registry.

The neutral default declaration path is `projects/projects.lisp` under `XDG_CONFIG_HOME`. Library loading and read-only consumers have no automatic output writer. Export paths are passed explicitly. Orrery is the initial publisher of `orrery/projects.json` and `orrery/projects.toml` under `XDG_CACHE_HOME`; its startup, reload job, reporting and context effects belong to the WM host. The two exports represent one candidate and are independently replaceable, with no cross-file transaction. When one replacement fails, report that destination and any already replaced counterpart while retaining the live snapshot.

JSON v1 retains its original project ID, name, nullable root and Boolean active fields. Optional metadata and string-array fields are additive. TOML provides equivalent records with absent nullable fields omitted. Both include inactive declarations and direct related IDs. External tools consume snapshots; they do not need the WM or the library's in-process locks.

## Governing decisions

DEC-459, DEC-460, DEC-464, DEC-465, DEC-466, DEC-467, DEC-477 and DEC-480 govern this boundary. The distribution, application roles, key bindings, context attributes, file picker and migration policy remain with Orrery's owning specifications. SL-053 delivered the capability; its tests are in `projects/t/`.
