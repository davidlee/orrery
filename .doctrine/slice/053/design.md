<!-- doctrine:section sec-01 -->
## 1. Architecture and boundaries

Orrery gains project-aware contexts and desktop commands backed by a small shared project library. The library owns declarations, project identity, local root resolution, direct project relationships and immutable publication. Orrery owns its contexts, focus, window placement, application choices and picker commands. A future planning application can load the library without loading Orrery or River; in a shared Lisp image it reads the same registry. External programs can consume its versioned JSON or TOML snapshot. The first release does not own people, clients, tasks, timeblocks, live terminal sessions or agent permissions.

The example is a project with a portable ID, a local root, a lowercase name and an optional relation:

```lisp
(define-project :root "~/dev/orrery" :description "River window manager"
  :related '("postal"))
(define-project "postal" :root "~/dev/postal")
```

`orrery` has an ID defaulted from its root's basename. `postal` above has an explicit ID. `Super+a s` opens the active-project picker and creates or visits the selected project's named context. `Super+a p` can select from any associated context or name another. The context stores only the project ID in the existing `project` attribute; the same ID may belong to many contexts. Commands resolve the current project through the registry, and use its primary directory where available. Changing the file manager or terminal role changes all generic commands that use it. No project declarations are required to start Orrery.

The diagram shows data ownership and dependency direction. Dashed arrows are independent external file readers, and never callbacks from the registry to consumers.

```mermaid
flowchart LR
    declarations["Private Lisp declarations"] --> library["orrery/projects<br/>stable IDs, roots, related IDs<br/>immutable registry snapshots"]
    library --> exports["projects.json / projects.toml"]
    wm["Orrery runtime<br/>contexts and project attributes"] --> library
    commands["Project commands, roles and picker requests"] --> wm
    commands --> library
    sister["Future planning application"] --> library
    exports -.-> zmux["zmux / other tools"]
    exports -.-> postal["Postal; owns authorization"]
    exports -.-> emacs["Emacs / goad"]
    commands --> picker["Optional Noctalia picker"]
    picker --> files["Optional fd/jq source process"]
```

The `orrery/projects` secondary ASDF system (DEC-459) lives in `orrery.asd` and `projects/`, with public package `orrery.projects` and a small declaration package. It depends on ASDF/UIOP, the existing JSON library, and a portable thread-lock library (`bordeaux-threads`); its fixed-shape TOML export needs no general TOML parser. Only the locks are portable: the library runs on SBCL alone, since it uses `sb-unicode` to check characters and `sb-ext:compare-and-swap` to commit a candidate once. It never depends on `orrery`, Wayland, the session command table or the user's config package. Loading it has no file-writing side effect and the default registry is initially empty. `orrery` depends on `orrery/projects`. Domain symbols remain in `orrery.projects`; the WM facade exports the project-aware commands and the small config-facing reader/launch bridge. The declaration package exposes the declaration vocabulary without importing WM internals. SPEC-008 owns the independent library contract, as a sibling of the WM process under SPEC-007 (DEC-459, DEC-480). See §7 for the integration boundary and pending ADR revision.

No project model is added to the WM's live context record or restart format. The generic attribute, validation preview, detached native reader, persistence, queries and events from SL-048 (DEC-414/417/419/421) remain the mechanism. No new arrangement behavior, project hierarchy, context grouping or permission rule derives from filesystem nesting or related-project metadata. Lower-level library state is not the WM state covered by ADR-002: a command captures a consistent immutable library snapshot while the context operations themselves remain on the WM thread. Timing-sensitive file discovery stays in the external source process under DEC-439.

<!-- doctrine:section sec-02 -->
## 2. Shared registry, declarations and resolution

### Data and ownership

Use one registry handle per consuming environment, and a default `orrery.projects:*registry*` initialized to an empty handle. The handle owns the last published snapshot, a short snapshot lock and a commit mutex. The commit mutex serializes only candidate installation and export replacement, never declaration execution or export staging. A snapshot contains an ordered vector/list of immutable records and read-only derived lookup data (ID lookup and symmetric adjacency). Private records contain owned strings and lists and are never mutably published across the API. Public accessors supply copies of mutable strings/sequences (including list elements); callers cannot use a `setf` writer or an implementation-specific shared mutable slot to change the registry through its public API. Internally, reads use a single captured snapshot, without a lock held during enumeration. The registry handle is explicit in API functions (default `*registry*`), supporting isolated tests and independent consumers without hidden global mutation. See DEC-460 and DEC-466.

| Field | Contract |
|---|---|
| `id` | Stable nonempty human-typeable identifier. Defaults to the chosen name; an explicit ID preserves references through name/root changes. Case-sensitive, retained exactly from existing declarations when valid. At most 256 Unicode scalar characters, excluding control characters, preserving the prototype’s printable-ID convention and the context attribute limit. Do not normalize explicitly chosen IDs or rely on their spelling as a shell/name fragment. |
| `name` | Lowercase unique project name; defaults to last component of normalized primary root, explicitly overridable. Derive the name part by lowercasing ASCII letters, folding `.` to `_` and replacing characters outside `[a-z0-9_-]` with `-` as needed for compatible session names. Lowercase an explicit override and require it to satisfy the resulting grammar; report any normalization collision, naming both declarations. A name must contain at least one alphanumeric character. |
| `description` | Optional string; useful to pickers and external tools. |
| `root` | Optional normalized absolute primary local path, independent of availability and active status. It is the default directory for WM/project launch and file picking. |
| `additional-roots` | Ordered list of normalized absolute local paths. Deduplicate equal roots within the project, including duplicates of primary root. |
| `active` | Boolean, default true; determines normal project picker membership, independently of root or directory existence. |
| `colour` | Optional RGB hex colour string (`#RRGGBB`), normalized consistently; passive registry metadata in this slice. |
| `related` | Optional list of directly related project IDs. Declare one side or both; after validating all declarations, derive mutual, unique neighbors with no transitive closure (DEC-467). |

`define-project` supports the old positional ID with keyword options, and the shorter new declarations. Accept either a leading string ID or `:id`, not both, followed by keyword pairs. Recognized keys are `:id`, `:name`, `:description`, `:root`, `:additional-roots`, `:active`, `:colour`, and `:related`; validate option shape, reject unknown/duplicate keys, invalid types, duplicate normalized names or IDs, and empty IDs/names. A rootless declaration must provide a name or explicit ID; in the latter case default its name from that ID. A primary root of `/` likewise requires an explicit name or ID. An explicit ID must be usable as a context attribute; a name is never parsed as an ID on association. User-facing examples and defaults (DEC-465):

```lisp
(define-project :root "~/dev/orrery")
(define-project :root "~/clients/acme/site" :name "acme-site")
(define-project "existing-id" :root "~/dev/renamed" :name "new-name")
(define-project "remote-only" :active nil)
```

The first and second declarations default ID from name; the third retains a stable explicit ID. Before changing a defaulted name or root basename that supplies the identity, add the old ID explicitly. There is no automatic identity inference across a declaration change. The migration retains existing positional IDs and makes the chosen lower-case name explicit when needed to preserve intended naming. A project with no checkout may still be active; directory presence is measured at point of use and never silently alters active status.

### Paths and direct relationships

Normalize POSIX path text lexically: expand `~` or `~/` relative to the home directory; other relative paths are also resolved against the home directory, consistent with the old `project-directory`. Collapse repeated separators, `.` and `..` with a floor at `/`, remove trailing separators except the root itself. Preserve case and literal filename characters, including shell metacharacters and pathname wildcard-looking characters in string paths. Accept strings and native pathnames convertible to literal path text; reject empty/invalid or NUL-containing paths. Normalization neither probes the path nor resolves symlinks. This preserves nonexistent root behavior, avoids path-pattern expansion, and lets external callers choose whether to supply logical or already resolved physical paths. At a filesystem boundary convert literal string paths with `uiop:parse-native-namestring`. Add a final slash before this conversion for a directory probe, preserving `/` as-is. Use the resulting pathname for `uiop:directory-exists-p`, declarations, cache/output files, executable probes and file-based operations; pass literal native strings to subprocess argv and child cwd. Never reinterpret directories such as `a[b]*c` through `pathname` or `ensure-directory-pathname` on a raw string.

Containment is equality or a normalized root followed by a slash boundary (root `/` matches all absolute paths). `projects-for-path` returns matching distinct projects, ranked by longest matching root first and original declaration order to break ties. A project with several matching roots appears once, ranked by its longest. Include inactive projects in reverse resolution. `project-for-path` returns the first of this list or NIL, retaining the existing most-specific behavior for ordinary callers. Nested roots are independent entries, and a tie from the same root does not erase either match. Authority-sensitive consumers must evaluate conflicts using the plural result rather than assuming a convenience result proves identity.

For `src` rooted at `~/.local/src` and `river` at its `river/` child, a file under River yields `(river src)` and `project-for-path` returns `river`; a sibling with prefix `river-other` only matches `src`. Neither containment nor activity creates a relationship. Validate `:related` references after the complete candidate is read, so forward references work; reject unknown IDs and self-references, deduplicate a pair and derive the inverse even if only one project declared it. `related-projects` enumerates direct neighbors in declaration order; `related-project-ids` supplies their stable IDs. Inactive but declared related projects are valid. No relation is a permission grant by itself. Export the canonical symmetric adjacency list, so external tools need no inverse-edge inference. Unresolved IDs keep the prior published snapshot on a failed reload; known projects not checked out on this machine can be declared rootless.

### Library API

These are provisional public names under the library's own specification; no WM symbols are required to use them. A `project-snapshot` is an opaque, immutable snapshot returned by `registry-snapshot`; read operations accept a captured snapshot (or the default registry snapshot) and return detached values. Where a caller needs multiple queries from one generation it captures and passes the same snapshot. Generation is monotonically increasing within a handle and is not persisted as project identity. A project's identity is independent of record identity.

```lisp
(make-registry)                       ; an empty independent handle
(registry-snapshot &optional registry)
(registry-generation snapshot)
(list-projects &optional snapshot)
(active-projects &optional snapshot)
(find-project id &optional snapshot)
(projects-for-path path &optional snapshot)
(project-for-path path &optional snapshot)
(related-projects id &optional snapshot)
(related-project-ids id &optional snapshot)
(project-id project)                  ; and project-name, project-root,
                                      ; project-additional-roots, project-description,
                                      ; project-active, project-colour
(define-project &rest declaration-options)
(prepare-project-reload &key registry file json-path toml-path)
(commit-project-reload candidate)
(discard-project-reload candidate)
(reload-projects &key registry file json-path toml-path)
(export-projects &key registry json-path toml-path)
```

`define-project` is a declaration form/function for use within the temporary construction environment bound during `prepare-project-reload`. It is not a live incremental edit primitive. It may be used from a library-owned builder scope for programmatic/test declarations; tests can equivalently use an isolated registry and temporary declaration file. Reject calls outside a builder rather than silently creating a mutable parallel registry. The declaration file is trusted local Lisp loaded with `*package*` dynamically bound to a library declaration package using CL and importing `define-project` (qualified public calls also work). Arbitrary extensions and side effects of arbitrary Lisp are not part of the rollback contract; the library owns its candidate and export operations only. Error conditions include explanatory record/field/path information. A malformed declaration, duplicate ID/name, or invalid related reference is an error for the whole load.

### Initial load, explicit reload and publication

The declaration default is `uiop:xdg-config-home "projects/projects.lisp"` (DEC-477). Registry keyword arguments default to `*registry*`; `file` defaults to that declaration path; omitted and explicit NIL `json-path`/`toml-path` both disable that format for every library call. `export-projects` with both paths NIL writes nothing. The library never automatically publishes on load. Orrery supplies its own configurable output paths (`uiop:xdg-cache-home "orrery/projects.json"` and `"orrery/projects.toml"`) through the host reload entry point. Separate-image readers can call the library with neither output and independent consumers use the same handle only when they deliberately share one. Use the Orrery command for reloading in a running Orrery image; direct library calls on a distinct handle are the synchronous development/standalone route. Direct library mutation of the host-owned handle bypasses the host and is outside its supported configuration contract.

`prepare-project-reload` captures the handle and its base generation under the short snapshot lock, then reads a present declaration file into a fresh dynamic builder, validates the complete candidate and stages the requested outputs. No registry or host commit mutex is held while evaluating Lisp, validating, or writing temporary files. A missing declaration file reports a distinct condition with the configured path. It creates no candidate, changes no snapshot and writes no export. Use an existing empty file to deliberately publish an empty registry. A candidate owns all temporary paths and its immutable project data. The caller must either commit or discard the candidate once, with an unwind cleanup if it is abandoned.

`commit-project-reload` takes the handle's commit mutex and checks its base generation against the current snapshot. A superseded candidate fails without replacing any path; cleanup discards its temporary files. A candidate prepared against the current generation replaces staged files, TOML first and the existing JSON last, and publishes a new generation through the short snapshot lock. Its mutex is held for this short boundary only. Readers see one complete immutable snapshot and do not wait on file evaluation. `reload-projects` is the synchronous convenience composition of prepare, commit and cleanup for independent callers. `discard-project-reload` releases staged files without publishing. `export-projects` similarly captures and stages the current snapshot before taking the commit mutex and checking its generation, then replaces only requested paths without changing generation. A concurrent successful publication makes an older prepared candidate or export fail rather than reordering updates. A caller retries against the latest generation if it needs another write.

```mermaid
sequenceDiagram
    participant H as Host or standalone caller
    participant P as Preparation
    participant C as Commit
    participant Q as Reader
    H->>P: capture base, load present file, validate, stage outputs
    Q->>C: capture snapshot
    C-->>Q: previous whole generation
    P-->>H: candidate or error/missing file
    alt caller still owns publication
        H->>C: commit candidate under commit mutex
        C->>C: check base, replace TOML then JSON, publish
        C-->>H: outcome and published generation
    else cancelled or superseded
        H->>P: discard staged files
    end
```

A validation or staging failure preserves the previous published snapshot and both existing files. A final replacement failure also retains the previous in-memory snapshot (DEC-460). If a previous rename already succeeded, its whole file may be ahead of the live registry until a successful retry. That is the explicit per-file atomicity boundary (DEC-464). Report the failing destination and any replaced output; reject coincident output paths before staging. The same rule applies when the previous snapshot is empty, including first startup with valid declarations but an unwritable cache. With no prior successful publication this means the project features see an empty registry until the operator fixes output settings/permissions or disables that output and retries. Ordinary WM operations remain available. No automatic purge of a prior cache takes place just because declarations cannot presently be loaded. There is one intended host publisher of the default paths and no cross-image transaction.

### Export schema

Maintain JSON version `1` and its original `id`, `name`, `root` and `active` records, with additive optional metadata. Write all projects including inactive in declaration order. `root`, `description`, and `colour` are JSON null when absent; `additional_roots` and `related` are string arrays (empty when none), and `active` is a JSON boolean. `related` lists directly connected IDs symmetrically. Use the existing UTF-8 jzon serializer, preserving the Boolean/null distinctions. TOML has the equivalent fields; omit optional fields when absent, write arrays as arrays and `[[projects]]` tables. For no projects write `version = 1` and `projects = []`. No generation-dependent identity field is required. Example:

```toml
version = 1
[[projects]]
id = "orrery"
name = "orrery"
root = "/home/user/dev/orrery"
active = true
additional_roots = []
related = ["postal"]
```

Serialize only this fixed schema (strings, booleans, integer version, arrays of strings and project tables), escaping TOML basic strings correctly, including quotes, backslashes and control characters, and writing UTF-8. No generic arbitrary plist serializer or runtime TOML reader is needed. Use an independent parser test such as Python's `tomllib` (Python is already in the development shell), compare normalized values to JSON, and test strings with spaces, quotes, non-ASCII and escapes, optional fields and empty arrays/registry. Export paths use the established same-directory temporary-file/rename method, with failed destinations tested before and after first replacement. No user-private declaration content is used in checked-in fixtures.

<!-- doctrine:section sec-03 -->
## 3. Orrery startup, project contexts and commands

### Host settings and reload control

Orrery owns the configurable `*project-registry-file*`, `*project-json-export-file*` and `*project-toml-export-file*`. The stock host enables both exports, and NIL disables that destination. Config changes affect the next request. The supported REPL/CLI path for the running session is `reload-project-registry`, which captures those settings and the host's default registry handle. Independent `orrery.projects:reload-projects` calls can use their own registry without publishing either output by default.

After `load-init-file` has completed or contained its own error, the main thread schedules the initial project load on the same task path used by explicit reloads, and releases restore hold without waiting for declaration evaluation. Bad or hung declarations cannot prevent init completion, context restore or normal WM operation. The first project actions read the last published snapshot (empty in a fresh image) until successful completion; status shows loading, no-file, ready or failed. A command that needs an unavailable project during startup reports the current load state rather than creating a context. At startup only, missing declarations are a normal unconfigured state, reported as `no-file` with the attempted path and no export changes. Explicit reload of a missing path reports failure with the path. An explicitly empty file publishes empty outputs. Invalid declarations and valid declarations with an export failure both retain the previous generation. A first-load export failure means an empty registry plus the path-specific failure, and the WM remains usable. No error in project loading aborts other init forms. A deployment check requiring projects considers `no-file` or `failed` a failed project check.

Socket command dispatch runs on the WM thread (`src/session/control.lisp:55-71`). Each host reload request records a new ticket, runs library preparation on a task thread and returns scheduled. Publish/completion always match the originating host and ticket. An explicit reload while preparation is in progress revokes the previous ticket and starts another attempt so a stuck declaration does not prevent a corrected file from loading. An existing task that never returns is not force-terminated. Limit outstanding preparation tasks to two per host (one current plus one superseded) to avoid accumulating threads. If the limit is reached, report that a still-running preparation must finish or the process must restart; the ordinary WM and library reads are unaffected. A later session in the same image does not wait on stale preparations, since those hold neither a registry commit mutex nor the host publication gate. The explicit synchronous library APIs can operate on independent handles while a host task waits.

The owner coordinates only a short final commit. A task first acquires the owner commit gate off the WM thread, then checks its ticket and live owner under a short state lock. Mark it committing before releasing the state lock. A superseded, failed or retired task discards its candidate and may not publish. If an operation is already committing, another reload reports busy without blocking the WM on filesystem work. The task calls `commit-project-reload` inside the owner gate. Its optimistic base-generation check prevents a stale result even if another explicit library caller prepared against the same handle. Main/session teardown marks the owner retired under the short state lock, releases that lock, then synchronizes with the owner gate off the WM thread to finish any commit already admitted. That wait is bounded: 5 s at the end of `main`, and in `stop` what is left of its timeout; when it runs out, a line on stderr says so. When River ends a REPL session and no `stop` is waiting, tear-down retires the owner and nobody waits; the admitted commit still finishes once, on its own thread. No commit can be admitted after retirement. Teardown never joins arbitrary declaration evaluation, and a late result may clean up its own staged files but cannot touch the published paths or WM state. Track the active task count independently of the latest ticket, so a late result cannot overwrite the current status or accidentally free another task's slot.

`project-registry-status` reports the host's current job state (`loading`, `no-file`, `ready`, `failed`, or pre-start `idle`), declaration path, currently published generation and active count, and an outcome/error message. The completion mailbox post updates the status only for the active ticket. The command reply means scheduled, not committed. Status is readable through the CLI without GUI notifications and does not require an event subscription.

In `src/session/projects.lisp`, use one host reporting helper for inspect and reload. It emits the message to the session's diagnostic stream and, when Noctalia is executable, sends `noctalia msg notification-show orrery MESSAGE` as literal argv. Catch notification failure separately so it cannot change project status or registry publication. An unavailable notifier leaves the diagnostic, `project-association` and `project-registry-status` usable; it never turns a successful reload into a failure. Report active count and generation on successful reload, and path, failure and any replaced output on failure. A normal absent startup file is a diagnostic and `no-file` status, without a startup popup. `inspect-project` uses the same helper for an explicit invocation, so a key user sees the same project information as a query user.

### Context association and resolution

Use the existing string-valued `project` key. A context's stable identity and name remain WM-owned; relation, root availability and active status cannot create, rename or move a context implicitly. `current-project-id` returns the explicit string (including a removed ID), or NIL for no/string-incompatible data. `current-project` resolves against one captured snapshot, and `current-project-root` retains a declared primary root even if the directory is absent. `current-working-directory` returns that root only when it is usable for launching, else NIL. An already associated inactive project remains resolvable and launchable if its primary root exists. A missing or malformed key, unknown project or missing root falls back to the normal launch directory. Preserve independent attribute keys and existing saved IDs across migration and registry reload. These readers and context commands run under the existing WM-thread contract, using `call-in-wm` at the public boundary when called off-thread. Move neither registry ownership nor validation I/O into WM context records.

At most one registry snapshot is used per WM operation. Resolve a selected active ID again at action time, prevalidate the proposed `project` patch using `checked-merge-attributes`, and apply through `set-context-attributes` in the same WM unit. Resolve an existing context by identity, confirm sequence membership where needed, and use the context's current attributes for preflight. A refusal changes neither focus nor context state. Existing `context_changed` events and restart state record the attribute; no new restart format or implicit registry-driven event is required.

| Command or query | Target behavior |
|---|---|
| `available-projects` | Active registry entries, snapshot order, compatible name/root/ID line output and existing JSON keys; include row `title` and optional description/root subtitle for the generic picker. A query for every project can expose equivalent public data if caller needs inactive entries; standalone readers and exports already expose them. |
| `project-association [context]` | Current/selected context's raw string ID, resolved name and primary root when known; keep the existing line semantics when no explicit context is passed. A known inactive entry is reported as such. |
| `project-contexts ID` | Sequence contexts associated with the exact ID, including unnamed ones, using ordinary ranked context items and retaining the legacy name/ID wire line projection. IDs identify rows; the name is presentation. |
| `associate-project [ID]` | Apply to the current context when an ID is passed directly, or capture the current sequence context ID in the project picker request. Picker action `associate-project-to CONTEXT ID` validates the captured context and project still exist/are active at commit; a context switch does not redirect the action. Clear also respects the existing attribute API. |
| `inspect-project` | Report the project name, ID and known primary root, with an inactive indication when applicable. If absent report no association, if unknown include the unresolved ID, and if the `project` value exists in a non-string form report it as invalid. Use the host reporting helper. |
| `setup-project-context [ID]` | Choose active project if no ID. Create the display-named context if absent, or use an existing regular one. An unassociated same-name context can be adopted; one already associated to this ID is reused; another project's ID or an overlay refuses. Treat a present non-string project value as a conflict requiring explicit correction. Preflight allocation/name and attribute patch before mutation. Set the association, then switch within the same WM unit. |
| `visit-project [ID]` | Choose active project, then open a project-scoped context picker. Visit a selected existing associated context or create a new typed context name. Existing selections are by stable `@id`; typed names are plain text. A new context may be created even when others exist. The action validates that existing choice still belongs to the project, or that the new name is free across all contexts. Refuse stale, retired, overlay or mismatched targets. |
| `create-project-context ID NAME` | Existing explicit create-and-switch entry, reusing the validated creation primitive. Refuse name collisions and invalid/inactive ID before touching the trailing blank. |
| `edit-projects` | Send the configured declarations file to the editor role. Ensure the containing directory exists so a missing file can be created on save. App and path checks precede spawn. |

Reuse the generic rows picker for project rows. Its action receives the project ID as a literal argument, so it need not extract a field from a tab-delimited label. Reuse the Noctalia `context` kind for the second step of `visit-project` with an overridden source (`project-contexts ID`) and action (`visit-project-context ID`). It already renders create rows and forwards a typed name or `@id` for a selected context. The action interprets only leading `@` as the reserved identity marker and uses the remainder as a literal name otherwise. A numeric typed name is never a sequence position in this path. The source filters by ID; the typed-name action validates against the whole WM rather than trusting the filtered names. No change to ordinary context picker semantics is necessary. Context row actions that operate on an existing row, such as rename, use the row's unchanged stable ID. Scope remains project selection; related-project selection in the embed picker is follow-up work.

The generic Noctalia request helper checks availability of `noctalia` and reports an actionable refusal if absent. Direct typed CLI commands remain available without the picker. Use argv fields and JSON serialization for requests, not shell interpolation of selected names. If an ID is no longer active or is gone, no new context is made. Between reading and acting use the captured ID and revalidate current project state; no project-name string is substituted for it. When the active project list is empty, the project selection entry points (`s`, `p`, and project association without an ID) report the host state through the reporting helper instead of opening an empty panel. For `loading`, `failed`, or `no-file` include the attempted declaration path and the available progress, failure, or missing-file message. For a successfully loaded registry without active entries, say that there are no active projects. A failed refresh does not hide active entries from the previous published snapshot. See DEC-461/471.

<!-- doctrine:section sec-04 -->
## 4. Application roles and launching

The application role is a user-overridable value in Orrery config. Built-in generic commands all call the same role implementation, and the role values may be changed at the REPL; they are independent of the project model. They use existing public command/key settings (DEC-223, REQ-042) without introducing a separate named application registry.

```lisp
(defun visit-with-emacs (&key directory file)
  (let ((target (or file (and directory
                            (concatenate 'string (string-right-trim "/" directory) "/")))))
    (append '("emacsclient" "-nc") (when target (list "--" target)))))

(setf orrery:*file-manager* "dolphin"
      orrery:*terminal* #'orrery:ghostty-terminal
      orrery:*editor* #'visit-with-emacs)
```

- `*file-manager*` is an executable string, a nonempty argv list with fixed arguments, or a function accepting `:directory` and returning argv for that directory. For a string/list append the target directory as one argument. Use existing valid project directory or a normal home/default directory if none. The default is `xdg-open`. `open-project-files` and the file action to browse a containing directory use this same role. Give commands absolute native path strings rather than shell-escaped fragments.
- `*editor*` is an executable string, an argv list, or a function receiving `:directory` and `:file` (each optional) and returning its argv. A fixed argv editor appends the file when present and starts in the given working directory; for a directory-only launch its child cwd is the directory and it receives no file operand. The example function passes the directory operand to the Emacs daemon for Dired, since its buffer selection does not inherit the client cwd. A fixed argv role is suitable for an editor that uses its startup directory. `open-project-editor`, `edit-projects`, and the preferred-editor file action use this role. `xdg-open` remains a separate system-handler action.
- `*terminal*` always selects a terminal adapter, stock Foot. The plain string/argv formats are for the file manager and editor roles (DEC-475). The adapter is a config function taking `:directory` and optional `:command` argv, and returning terminal argv and a nonempty window app ID. It does not itself spawn. `open-terminal` calls it and launches with the requested child directory, reusing the same claim mechanism as `spawn` if the caller supplies claim attributes or a matcher. `spawn-terminal` is the existing no-argument command used by `Super+Return` and project mode. Generic command launchers and optional integrations can call `open-terminal`; it uses an ambient project directory when asked by the calling command. An explicit provided directory overrides the ambient one. Custom adapters that use daemon or client modes can pass the directory explicitly and return their actual app ID.

`open-terminal` is a Lisp facade function with keyword directory, command, and the existing applicable spawn claim options. `command` is an argv vector/list of strings or absent (launch the terminal's ordinary shell). Final argv and claim identity are checked before a process starts. No shell is implicitly inserted around user argv; filenames and flags with spaces or shell metacharacters remain single arguments. The adapter itself chooses its available command separator. The application-specific prefill behavior in the author's Ghostty workflow (enter text without executing it) stays in config. Wait/no-wait editor behavior is deferred (DEC-476).

### Shipped adapters and stock editor

Adapters for Foot, Ghostty, and Kitty satisfy DEC-469. Local installed help/config output confirms Foot positional command plus `--working-directory` and `--app-id`, Ghostty's `-e` plus `working-directory` and `class` config keys, and Kitty positional command plus `--directory` and `--app-id`. Validate the installed versions against these conventions during implementation. The prototype's one-off Ghostty and Kitty launchers are examples, not the new public contract.

| Adapter | Argument behavior | App ID |
|---|---|---|
| `foot-terminal` | `foot` plus `--working-directory=DIR` when supplied, followed by optional command argv using Foot's positional command syntax. | `foot` |
| `ghostty-terminal` | `ghostty` plus `--working-directory=DIR` when supplied; add `-e` then the command argv only when supplied. | `com.mitchellh.ghostty` |
| `kitty-terminal` | `kitty` plus `--directory DIR` when supplied, followed by optional positional command argv. | `kitty` |

The default adapter uses a stable app ID as listed, and the built-in arguments set that identity explicitly where required for claims. Confirm actual Wayland app IDs in the headless Foot check and provide argv-level checks of Ghostty/Kitty option ordering. Other terminal emulators are optional. If a user wants customized window identity or a launcher binary, a custom adapter can return it. An unclaimed launch is unclaimed even though the adapter knows the app ID; `open-terminal` forwards it only alongside a claim request. `Super+Return` may launch a project terminal while the current context has an available primary root; outside projects use the ordinary terminal path and cwd behavior.

The stock editor role runs `$EDITOR` or `vi` (blank/unset EDITOR) through the selected terminal adapter, with cwd set by the launch intent and a file argument only for a file edit. Parse EDITOR as executable argv words, with whitespace separation, single/double quotes and backslash quoting, and no shell expansion. Reject invalid quotes, missing executable, or unquoted shell operators; users needing shell evaluation can select a script or Lisp role function explicitly. File names enter the resulting argv as individual data operands. Test EDITOR with an executable plus arguments and a file path containing spaces/metacharacters. The fallback `vi` is checked through the same executable availability code. A missing editor or preferred terminal reports the problem before a GUI process is launched.

### Launch primitive and errors

Extend the existing `spawn` edge (`src/session/session.lisp`) with a structured argv form and optional `:directory`; preserve the old shell-string form for existing callers. A supplied directory is a child working directory, passed through `uiop:launch-program :directory`; a local probe verified the child can start in `/tmp` while its parent cwd stays unchanged. The managed session's current Wayland/cursor environment and optional activation token are carried in both forms via the existing launch wrapper. `spawn` testing covers strings, literal argv and directory with and without claims. `:directory` by itself never requests a claim. Keep capture of placement context and prelaunch claim validation in the same WM unit (ADR-006, SL-052). Missing activation support retains SL-052's existing fallback.

Validate proper nonempty argv, NUL-free strings, a usable cwd and executable availability before launch or claim registration. Use the one literal native path conversion from §2 for all availability probes, including wildcard-looking paths and argv executables with a pathname. Resolve by explicit pathname or PATH under the child cwd, following existing process search semantics; reject missing/non-executable programs with their program names. Do this for literal launch argv from settings, role functions and terminal adapters. Keep the original shell-string escape hatch and contract; Orrery cannot preflight every command in arbitrary shell code. Conditions from malformed adapter returns are contained just like other config command failures. A successful exec attempt does not promise the external app creates a window. Stock role errors go through the existing command refusal/error surfaces, and missing Noctalia cannot prevent execution of a valid direct Lisp/CLI launcher.

<!-- doctrine:section sec-05 -->
## 5. File picker, file actions and optional tools

`find-project-file` uses a single captured current project and valid primary root to open the existing rows panel (SL-050, DEC-468). It includes that root in both the source and action argvs. Additional roots stay usable for identity resolution and are not folded into this source in this slice. A context switch, registry reload or root change while the panel is open does not retarget file operations. If the captured root is no longer usable when an action needs it, report a path error rather than rebasing onto a new root.

Promote the current POSIX shell source to `bin/orrery-project-files`. It accepts `ROOT [hidden] [PAGES]` as argv and emits an ordinary JSON row array or the existing paged count and numbered JSON files. Preserve hidden toggle and previous setting persistence, use NUL-delimited enumeration, honor fd's normal ignore behavior, and preserve paging limits and completeness/failure semantics of the Noctalia rows protocol. Use POSIX with fd and jq as optional feature dependencies. Fix the current `${1%/}` root edge: `/` remains `/`, and relative labels use one leading root separator. Keep a captured absolute root as input to the source and compute relative labels using path boundaries. Include platform-aware discovery of fd (packaged `fd`, or configurable wrapper such as `fdfind` on other distros) and actionable errors for missing dependencies or an unreadable root. Invalid/failed enumeration must not print a successful page count. No enumeration or subprocess runs in `defquery`; only the external source enumerates (DEC-439).

The picker source's executable is a configurable argv prefix, default `("orrery-project-files")`. Resolve its executable against the managed session's PATH when building the request and put the resulting absolute executable pathname in the source argv. Missing or non-executable source refuses before opening the panel. Resolve the `orrery` executable similarly for the project-owned source/action requests. Noctalia starts those argvs in its own process environment, so successful execution does not depend on the panel process having the same PATH as the WM. The existing default source/action of unrelated ordinary picker kinds retains its own documented PATH contract. The separate Nix `orrery-project-files` package installs that executable and supplies `fd` and `jq` in its wrapper PATH. Install it alongside `orrery-cli` and the Noctalia picker for this feature, while the WM, CLI and standalone registry have no dependency on the file-source package. In a source checkout or non-Nix install, install `bin/orrery-project-files` on PATH or set the absolute source prefix, and install fd/jq. The Noctalia plugin remains optional and uses the existing `rows` request shape; there is no new project-files kind. Document the expected PATH for processes started by the WM and picker. The public source failure returns nonzero/stderr so the panel surfaces it through the same error handling as other rows. The packaged source carries its tool PATH; a source-checkout wrapper must make fd/jq available to its child or run them by absolute path. Commands that do not use this feature continue to operate without the source, Noctalia, fd, jq or wl-copy.

The file action list is a documented config setting with entries comprising a stable action ID, human title, implementation function and optional preferred extensions. Resolve it at selection time; a removed/unrecognized ID refuses, including when the menu was opened before config changed. `file-actions FILE` is a cheap JSON query returning `id`/`title`, sorted by first extension preferences and remaining configured order, matching the current stable prioritization. Tab requests actions for the selected file, and Enter runs the first applicable choice. `act-on-file ROOT FILE ACTION` receives the captured root, exact absolute file text and chosen ID. Validate syntactically that the file is within ROOT on a slash boundary; string argv carries literal spaces, Unix wildcard characters and leading punctuation. Do not reinterpret typed paths through the shell. A config action can choose an application via the published launch functions or provide its own invocation; it receives the original file path and capture root. Fresh extension preferences can override default order. The default list is:

| ID | Label and behavior |
|---|---|
| `edit` | Open in preferred editor; default for ordinary source/text/unknown extensions. |
| `open` | Open in system default handler (`xdg-open FILE`); prefer common media/document extensions as the prototype does. |
| `browse-parent` | Open the containing directory with the preferred file manager. |
| `terminal-parent` | Open the preferred terminal at that directory. |
| `copy-absolute` | Copy the absolute path using `wl-copy -- FILE`. |
| `copy-relative` | Copy the path relative to the captured root using `wl-copy -- RELATIVE`. |

The containing-directory helper handles an entry directly under `/`; relative path checks reject `..` escape and sibling-prefix lookalikes while preserving actual file characters. Copy is optional and a missing `wl-copy` reports only that action's failure. Media preferences and action IDs are inspectable and overrideable per REQ-042. App-specific actions such as opening an Emacs frame, custom Ghostty prefills, or attaching a zmx session remain supplied by config or optional adapters. These functions should depend on role/window APIs rather than on a particular installed tool in the core.

<!-- doctrine:section sec-06 -->
## 6. Defaults, compatibility and config migration

### Shipped mode and public entry points

Ship `project-mode` under `Super+a` as a one-shot mode, with plain and Super-held variants of its second keys as in the prototype (DEC-471). The user's additional `Super+Alt+p` synonym can stay in config. The keys call ordinary registered commands, so the same command table serves key help, the REPL and the control socket. Use the existing default override mechanisms (REQ-042). The optional zmux `z` binding and Emacs-specific mode come from config.

| Key | Shipped command |
|---|---|
| `e` | `open-project-editor` using the editor role and ambient directory |
| `t` | `spawn-terminal` using the terminal role and ambient directory |
| `f` | `find-project-file` |
| `Shift+f` | `open-project-files` using the file manager role |
| `p` | `visit-project` |
| `Shift+p` | `edit-projects` |
| `r` | `reload-project-registry` |
| `a` | `associate-project` |
| `c` | `clear-project` |
| `i` | `inspect-project` |
| `s` | `setup-project-context` |

`Super+Return` keeps its existing shipped command name, now using the terminal role. The facade exports these registered commands, `project-mode`, the role values/adapters, `open-terminal`, WM project readers and documented picker/action configuration. Standalone registry APIs, declaration names and project record accessors are exported from `orrery.projects`; existing declaration file forms remain usable through the library-owned load environment. Do not export the library's struct symbol through the WM facade. Config can use qualified library names for domain readers and the facade for WM commands; it needs no layer-package internals for the promoted workflow. External processes can read the versioned cache without starting a River session, and can use direct project commands/queries when there is a running session. Retain raw ID readout for associations and stable CLI names, and capture project IDs rather than display names in other tools' path resolution.

### Paired, reversible migration

Orrery's command table keys commands by their printed names, and a config package that `:use`s Orrery can inherit newly exported symbols. Loading `config/projects.lisp` from the older config with the new facade can redefine shipped commands or fail on a struct collision before bindings load. A synthetic SBCL probe reproduced incompatible structure redefinition when exporting `PROJECT`; see the independent sufficiency assessment and checked evidence in `research/research.md`. Passing just the new core's tests does not establish compatibility with the user's init.

Use a feature-detected migration of the actual personal config, with rollback of the config and core as a pair:

1. Construct the migrated configuration in a scratch copy for the new capability. Keep the private declarations separate from the repo. Preserve existing explicit IDs exactly, choose the intended normalized lowercase names (record explicit name wherever the new default would change the meaning), and move/copy them to the neutral path or set an explicit path override. Keep an untouched private backup during rollout. Stop with a clear report if a pre-existing ID/name cannot be represented or collides after normalization, rather than silently rewriting associations. Read the host startup status to verify the exact declaration path loaded. Missing/malformed declarations retain the prior export independently of other init success.
2. Add a short compatibility load branch in the personal init before shipping a core that exports the new commands. Detect the new library and facade symbols through `find-package`/`find-symbol` rather than interning or reading unavailable package-qualified forms. Select whole old/new config files at load time; on a compatible core, load the retained Emacs/optional integration definitions and custom settings only. On old core, load the previous registry, commands and bindings using the old file. Guard the associated `bindings.lisp` branches as well; a `defkeymap` in old config must not reset the shipped mode. A new core with an unmigrated local declarations file must report the chosen neutral path and allow a path override; it must not interpret the old file automatically in a package with conflicting symbols. Config using the compatibility branch may override the declaration path during cutover when that avoids two live copies of data.
3. Before promotion, use a throwaway headless session to verify the compatible config against the old core and the new candidate, including load order, bound keymap, default/override roles and expected project queries. Require `ready` with the expected project ID set and path for the migration fixture. In the missing-file negative control keep a populated scratch export and observe no-file plus preservation, while the deployment check fails. `scripts/check-config` checks init and operations with isolated runtime/cache; it currently links only the Orrery config directory, so supply a test-owned or explicitly chosen declaration file into its temporary XDG config tree for the project check. Extend it with an explicit declaration fixture input and report startup project-load failure for that check. Do not read live user declarations in the repository's automated tests. An authorized deployment check may use a scratch copy of the user's declarations and config, with logs and export paths contained. Make the new branch pass the existing IMP-179 promotion check before moving bookmarks.
4. On the compatible promoted core the user's config uses shipped roles, projects and generic keys, retaining personal declarations, app choices, Emacs modes and the optional zmx binding. Verify saved context associations resolve by the exact old IDs. Supply the Emacs editor function with the directory operand path as in §4, so `Super+a e` opens Dired as during the prototype. Case-only changes of project name do not rename an already-associated context. Report contexts whose name differs from what setup would find only by case, with the option to rename them explicitly. A newly created lower-case context and the former capitalised context can both legitimately retain the same association; `visit-project` reaches either. Retire the legacy project-registry Lisp, generic command definitions and duplicated mode bindings after successful migration and compatibility confirmation. Keep the one-time rollback copy outside the active config; a rollback to the old core restores the matching config and previous declarations if the compatibility branch has already been retired. Do not reload a live personal session unless the user requests it.

This migration is specific to the single personal prototype. No general import, history or weak-table migration is introduced. The exported v1 JSON path and original fields remain usable. Upgraded clients can read additional fields and TOML. Zmux IMP-020 can be implemented after the naming and export contract is shipped; keep git worktree identity and existing path fallback when the optional registry cannot identify a project. Postal permission and embed-picker changes, additional project resource resolvers, and general release packaging are independent follow-ups (IDE-041).

<!-- doctrine:section sec-07 -->
## 7. Verification, code impact and specification ownership

### Behavioral evidence

Each suite supplies its own config, paths, PATH entries and declarations (STD-001). Unit tests drive public readers and launch planners; WM tests drive real commands and externally observable state, not just hand-constructed structs (STD-002/005). Use existing wait predicates, barriers and condition notifications rather than guessed timings (STD-004). Share test fixtures using the established `t/fixtures/` patterns (STD-003).

| Case | Evidence and counterexample |
|---|---|
| Standalone project library | Load `orrery/projects` in a fresh image without `orrery`, CFFI, River, socket or user config. Exercise builder, readers and export there. Assert the rest of the WM package/systems stay unloaded and no outputs appear until explicit load/export. |
| Identity and path resolution | Declare default basename/name, explicit disambiguated name, existing positional ID, explicit ID surviving name/root rename, a rootless active project and an inactive rooted one. Reject duplicate ID/normalized name, bad options and invalid paths. For the `src`/`river` nesting witness verify the plural match order and singular result, shared root tie, literal filename characters, slash-boundary siblings, `/`, multiple roots in one project, dot segments and nonexistent roots. |
| Related projects | A declares B and B declares C; assert B sees A and C, A does not see C, exports give canonical direct adjacency, duplicate declarations collapse, forward references work and an unknown ID/self-reference retains the previous snapshot. Related metadata alone causes no WM/Postal policy change. |
| Load and export rollback | Begin with valid generation and parse both outputs using independent decoders. Verify malformed declarations/export staging preserve both bytes and live state, and injection after one final rename reports the replaced path while retaining live snapshot. Retry repairs both. Drive a staged writer and reader with a barrier; readers see old complete values during staging, then new, and public returned lists/strings cannot mutate either snapshot. Exercise no-project JSON/TOML, omitted optional fields, exact version-1 fields, UTF-8 and escapes. |
| Startup and hot reload | Start stock/configured isolated sessions with a missing file, a valid registry and malformed declarations. Show ordinary keymap/config markers and context commands are usable even when project loading fails. Keep a populated export, remove the declaration file, and verify startup no-file/explicit reload failure leave the bytes alone; then deliberately load an existing empty file and verify empty exports. On first load with valid declarations and a failing export, verify the empty library state, diagnostic and usable ordinary WM. Block preparation A, start and complete preparation B against the corrected file without waiting for A, then let A return and prove it cannot commit or replace B's status. Test the outstanding-task bound; the same session still serves windows/contexts, and a successor host in the same image is not blocked on A. Verify a late task cannot publish after owner retirement and a commit admitted before retirement completes exactly once. Check scheduled/ready/failed and active count through CLI and notification/log fallback with missing Noctalia. After startup failure or no-file, invoke the project selection entry points with an empty active list and assert a path-specific message with no panel launch. Also verify a failed reload leaves the previous active rows selectable. |
| Context projections | Via real CLI and a representative mode input create one named context on demand, reuse by name/ID, visit an additional context, preserve unrelated attributes and restore both associations under the same River after restart. Retire a picker target or change context before approving selection and demonstrate correct refusal/captured-target behavior. Include inspect-project reports for known, inactive, unknown, malformed and absent associations. Check inactive or unknown direct action fails before mutation; already-associated inactive directory works; project rename and explicit ID do not rewrite context names. Include same-name conflicting project, non-string attr, malformed registry and full attribute record witnesses. |
| Role launches and claims | Fake executables recording literal argv, cwd and environment prove one configuration point changes all role call sites. Verify no argument splitting, missing program report, ordinary cwd fallback, editor file-versus-directory (including the Emacs directory operand), EDITOR tokens and vi default. Put existing roots with literal `[` and `*` into the availability/launch cases and assert the child arrives at the literal path. Test Foot/Ghostty/Kitty planners for no-command/command and explicitly requested cwd and app ID; smoke real Foot inside headless River including the claimed-window path if supported. Ensure a `:directory`-only spawn does not allocate a claim, and existing string spawns retain the SL-052 contract. Test that uninstalled optional viewers/Noctalia/copier affect only their own commands. |
| File source and picker actions | Feed temp roots to shipped source, including hidden/ignored paths and filename punctuation; exercise error/empty sources, `/` behavior and paged completeness with bounded fixtures/test FD. Change the current context/root after opening the picker and inspect returned argv/action to prove the captured root survives. Exercise default and override extension action ordering, invalid action ID, literal path containment, and all role call sites through a fake adapter. Open a panel request with divergent WM/Noctalia PATH values and verify the absolute source and action executable path survives the boundary; a missing source refuses at the opener. Luau tests cover existing row/create and pager contracts when a request override is used. |
| Public surface and distribution | Verify facade exports and arbitrary config package caller usage; validate separate ASDF load closure; show CLI and optional packaged file-source binaries are discoverable by the launcher. Headless check stock WM without projects, preferred personal apps or picker dependencies. Use isolated paired migration check and separately authorized personal deployment check; do not depend on private config in tests. |

Use the focused standalone checks, `just gate`, `just integration` for real River behavior, and `just perturb` with explicitly supplied role settings/config. Include new systems in zero-warning lint and add role/path/keymap values to default perturbation as appropriate (POL-001/002). The test process may use Python `tomllib` as an independent TOML oracle; the runtime does not require it. No runtime behavior in this design draft is claimed verified. Small local probes established launch-directory semantics and the migration package collision; terminal argv conventions were read from installed help, pending runtime confirmation.

### Code impact

The following are design targets; the implementation plan narrows owned components and test paths per phase. Paths in the personal config are untracked by the Orrery source delta and verified using the migration check.

| Target paths | Intended change |
|---|---|
| `orrery.asd`, `projects/**` | ASDF systems `orrery/projects` and independent checks, package, registry model, staged declarations and exports. Declare `bordeaux-threads` alongside existing jzon for portable mutexes. Add dependency from the WM system, never the inverse. |
| `src/packages.lisp`, `src/session/session.lisp`, `src/session/programs.lisp`, `src/session/projects.lisp`, `src/session/main.lisp`, `src/session/restart-state.lisp`, `src/wm/wm.lisp` | Focused facade exports, existing launch/claim primitive with argv and cwd, program lookup and launch checks, host project owner/worker and startup/shutdown containment. |
| `src/commands/projects.lisp`, `src/commands/applications.lisp`, `src/commands/file-actions.lisp`, `src/commands/queries.lisp`, `src/commands/commands.lisp`, `src/commands/keymaps.lisp` | Context commands, row requests, file actions, role/adapter launches, replace the hardcoded terminal command and register default project mode. Reuse existing validation, command table, context and spawn mechanisms. |
| `bin/orrery-project-files`, `flake.nix`, `justfile`, `scripts/lint.lisp`, `scripts/perturb-defaults.lisp`, `scripts/check-config` | Source and optional package/install route, add `bordeaux-threads` to the Nix SBCL system package set and document it for stand-alone non-Nix builds, lint/check coverage and paired migration evidence with explicit declaration fixture. |
| `t/**` | Facade/layer checks and dedicated isolated host/WM/role/CLI/end-to-end fixtures; extend existing headless session tests. Standalone library tests live with the separate project system, and use shared fixtures where the system boundary permits. |
| `contrib/noctalia/README.md`, `contrib/noctalia/picker/test/**`, `docs/projects.md`, `docs/architecture.md`, `docs/contexts.md`, `docs/layout.md`, `docs/configuration.md`, `docs/control-socket.md`, `docs/keys.md`, `docs/session.md`, `README.md` | Document project choices, schema/public API and CLI, mode, optional dependencies and portable install paths; exercise picker request overrides in existing test suites, avoid adding a new kind. |
| The personal config, in its own repository and so not a selector | Compatibility branch, archived old prototype copy during rollout, confined temporary checks, migration of declared IDs and app choices, retirement of generic prototype code. Private declaration content stays out of the repository and fixtures. |

No River fork change, new widget UI, shared configuration server, session protocol feature, project management database, or restart-schema change is required. Rediscovering project names from windows, broad release packaging, additional resource references and changes to other repositories are outside the design target.

### Governing contracts and spec changes

The project registry is a new independent domain boundary. Its own tech specification will own declaration and normalized path semantics, IDs/relationships, prepare/commit and export contracts (DEC-459). PRD-003 supplies immediate config-promotion and integration intent. SPEC-001 owns runtime, command dispatch and spawning, SPEC-003 owns context semantics, SPEC-004 owns existing persistence, SPEC-005 owns config/facade defaults, and SPEC-006 owns input/keymaps. Keep cross-spec references at the boundary.

DEC-480 places the shared project library (SPEC-008) and the existing WM process (SPEC-001) as sibling containers under the system context (SPEC-007). SPEC-001 uses SPEC-008; the library has no inverse dependency. SPEC-008 owns the independent declaration, root/relationship, publication and export contracts under the product rationale of PRD-003. The WM specifications own the host behavior at that boundary. REQ-070 through REQ-073 cover the planned library behavior.

REV-057 proposes the ADR-002 clarification for the independent immutable project snapshot capture and off-WM reload worker. The design owner obtains the user’s approval and applies that revision through Doctrine before the first implementation phase introducing either handoff. The plan orders that governance change before the dependent implementation. Only the registry handle synchronizes its non-WM state; the WM thread owns project associations and receives job statuses through its existing mailbox. Keep reversible WM operations under ADR-006; registry publication and process effects sit outside WM rollback. This design does not authorize changing a governing ADR by itself. Preserve DEC-439’s governing off-thread source and captured-root rules. Its original config-only deployment was specific to SL-050; DEC-468 is the later accepted exception for shipping this project source, alongside other config sources. The design owner records that reading in the spec links/draft and the implementing phase documents the installed source as authorized by DEC-468; no broad change to DEC-439 is required. Reflect the new configurable app roles and default mode in the owning specs without adding a formal extension kind. Reconcile delivered behavior and evidence into the owning specs after implementation.

