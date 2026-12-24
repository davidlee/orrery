# Orrery system context

Orrery comprises the WM process (SPEC-001) and an independently loadable shared project library (SPEC-008). The WM controls windows and contexts through River and reads the registry to resolve project associations. A program can load the library without the WM or share the registry when it runs in the same Lisp image. External programs can read published project snapshots without loading Lisp. Orrery's initial project promotion and integration rationale is in PRD-003 and DEC-480.

```mermaid
flowchart LR
    river[River compositor] --- wm[WM process]
    lisp[Other Lisp consumers] --> projects[Shared project registry]
    wm --> projects
    projects --> exports[Versioned snapshots]
    tools[External tools] --> exports
```

The drawing shows the direction of integration. SPEC-001 governs the WM process, its runtime, protocols and components. SPEC-008 governs project identity and registry publication. The host integration determines when to load declarations and who publishes the cache. Applications own their own contexts, sessions, agent permissions and planning state.
