# DEC-117: Control socket queries: contexts, windows and commands, with snake_case keys and ids; window commands are attach, detach and move

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Note (2026-12-19, SL-042 reconcile, RV-265; user reply "y")

The consequence "a window switcher needs the deferred focus-window command" is stale: IMP-065 shipped `focus-window`. SL-042 extended the queries this decision set: `contexts` gains `recency` (DEC-373), `windows`/`orphans` gain `identifier`, `width`, `height`, `tree` items gain structured fields (DEC-369), and a `plan` query serves one context's display plan (DEC-365). SPEC-001 § Control interface (REV-047) holds the current field lists.
