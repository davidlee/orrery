# Extend the shared project model with resource associations and portable identity

## Intent

The user (2026-12-24, SL-053 inquiry) supplied further thinking in `projects2.local.md` for the shared project library and its future consumers. The library should own what identifies a project and the declared evidence that something belongs to it. Consumers own their respective operational state and interpretation of those facts.

Project identity is portable, while checkout directories and activity/availability can differ by machine. A project may be known without a checkout and may be known without being active. Preserve that distinction as the schema evolves.

## Directions to develop after the first promotion

- Intrinsic metadata: alias/history, tags and groups, optionally icon. DEC-466 includes description, additional checkout roots and colour in SL-053. A shared colour can give project identity across WM chrome, editors, terminals and planning views; visual integration remains consumer-specific. Determine which fields are cheap and justified in SL-053 before deferring the others.
- Resource associations: declared repositories, URL prefixes/domains, note and external identifiers, channels and other references. Distinguish declared ownership from discovered evidence and from related/reference resources. Preserve multiple legitimate matches and match provenance; retain a convenient most-specific path resolution for consumers that need one answer.
- Relationships: named groups or simple explicit relations between independently useful projects. The user identified Postal project permissions as a promising near-term consumer of declared related projects (2026-12-24); DEC-467 includes the mutual direct relationship data and lookup in SL-053. Postal policy and its existing RSK-002 authority-ID collision risk remain separate. The user also identified a near-term Orrery embed-picker consumer, e.g. surfacing contexts associated with related projects. Picker use is an independent consumer behavior, not a restriction on embedding. Defer hierarchy and inheritance until demonstrated use.
- Namespaced consumer preferences, where there is demonstrated need. Consumers own project-specific WM layouts, editors, startup commands and other behavior. Decide the data contract and export/validation implications before adding arbitrary extension data.
- Consider an explicit registry object with an independently bound default and a documented change notification/publication mechanism as real second consumers emerge. The current promotion already chooses atomic snapshots and a separate ASDF system. Respect DEC-223 in Orrery; do not introduce a general hook mechanism without a justified named extension point.
- Preserve an independently usable, versioned export. Further optional discovery adapters (e.g. Git metadata) should remain separable from the domain system.

Administrative entities such as organisations, clients, engagements, people, billability and accounting belong in the future sister application or other appropriate consumers. Orrery owns contexts and focus; zmux owns sessions; Postal owns agents; editors own buffers; Org and the planning application own tasks/plans and timeblocks; activity capture belongs to its consumer. Link those entities by project identity rather than storing their live state in the registry.

## Sequencing

SL-053 first establishes the shared model, declaration/reload and export contract, and the project-aware WM commands. Review this idea against the first specification once locked. Split new work by real consumer needs and keep the shared model compact. No scope commitment to implement every field or adapter in the idea has been made.
