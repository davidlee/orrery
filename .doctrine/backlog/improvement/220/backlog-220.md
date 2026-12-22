# IMP-220: Persistent context extension attributes

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** Implementation and tests landed under SL-048: `context-attributes`/`set-context-attributes` (`src/commands/queries.lisp:53`, `src/wm/context.lisp:410`), format 13 and snapshots (`src/model/restart-state.lisp`), events, tests including fresh-process witness; commits `a962ee03`, `a5a467bf`, `305c5cbd`, `70127db3`; PHASE-05 evidence recorded. [read]
- **Left:** SL-048 is still `started`; apply reconcile deltas and close it.

The personal project-aware config now declares project IDs, associates live
contexts with them, and uses those associations for Emacs, Ghostty and Strata.
Its weak table keys associations by the live context object. Interactive
associations disappear on restart, although the context ID, name and arrangement
are restored. The setup command can recreate configured mappings only.

Extend the existing SL-015 bounded extension attribute facility to contexts.
Use the same merge, validation, JSON field and command-table conventions;
carry the record through the ordinary snapshot, restart-state and event paths.
The config can then use the `project` string attribute and retire its side table.
Projects, roots, activity flags and launch policy stay in personal config.

Design must settle whether an attribute-bearing unnamed empty context is still
blank and which context roles may be written and read. Use the existing
optional-field restart compatibility path. The user accepts recreating old
interactive associations by hand or with declarative setup; omit bespoke
prototype migration tooling.
