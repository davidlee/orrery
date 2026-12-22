<!-- doctrine:section sec-1 -->
## Context attributes and their owners

A project-aware configuration needs state tied to a context's identity, across layout edits and across an Orrery restart within the same river session. The context's name, position, cell and windows can change independently of its external attributes. Each live context owns one bounded extension record, initially empty. This covers sequence contexts, the pin and pads (DEC-414, DEC-416). Project association is one use of that record; the config owns the key `project`, the local registry and its launch policy.

The same grammar and merge rule already used for windows govern this record. Keep parsing, validation and merging in the model layer (ADR-003), live ownership in the WM layer, public operations in the facade and command table, and saving and streaming through the existing immutable snapshots (ADR-002, ADR-005). No new River protocol request is needed.

This shows the write path and the state derived from it.

```mermaid
flowchart TD
    Wire["Socket command: context designator + JSON"] --> Parse["Existing argument parser"]
    Lisp["Config or REPL: designator + alist"] --> WM["WM thread (call-in-wm)"]
    Parse --> WM
    WM --> Resolve["Resolve a live context"]
    Resolve --> Merge["Validate payload and preview bounded merge"]
    Merge -->|valid change| Set["Replace the owned record; tidy the sequence"]
    Merge -->|valid, equal| Done["Success"]
    Merge -->|invalid| Refuse["Refusal before mutation"]
    Set --> Publish["Manage cleanup: publish immutable snapshot"]
    Publish --> Saver["Saved facts differ: saver writes format 13"]
    Publish --> Events["Stream subscriber: settled snapshot differences"]
    Set --> Done
```

The facade read returns an independently owned alist. A query constructs JSON from that record; the saver and stream consume the snapshot's immutable record. The project setup can preview its entire batch using the same pure checked merge before it invokes the WM setter (DEC-417, DEC-419, DEC-421).
<!-- doctrine:section sec-2 -->
## Record grammar, preview and mutation

Reuse `src/model/attributes.lisp`: a record is a proper alist of distinct case-sensitive string keys to strings or proper nonempty lists of strings, sorted by key. A patch uses that same shape but permits NIL as a value to delete a named key. The existing key grammar is 1–64 characters from `A-Za-z0-9._-/`; a string value is 1–256 characters; a list has 1–16 strings. Accept only Unicode scalar values in attribute strings (code points 0 through #x10FFFF excluding #xD800–#xDFFF). The JSON parser already rejects unpaired surrogate escapes, but SBCL can hold a surrogate in a native string. For native patches and supplied stored records, check each string with the shared value predicate before JSON encoding or UTF-8 byte measurement, including strings in lists. The wire parser supplies legal Unicode strings and shares that predicate. A non-scalar string returns a validation problem instead of an encoder condition. The payload and merged record each have a maximum of 32 keys and 8192 bytes of compact UTF-8 JSON. A deletion is JSON null on the wire, and counts toward the payload bounds before merging. An empty patch leaves the record equal to its former value. No bulk replace or clear is added (SPEC-001, DEC-169–173, DEC-417).

Provide a pure public `checked-merge-attributes (record patch)` returning `(values merged nil)` when accepted or `(values nil problem)` otherwise. Empty NIL is a valid merged record; inspect the second value for refusal. It validates the supplied record and native patch structure, distinct keys, grammar and both size bounds before returning a canonical record. The native patch uses exactly the JSON key/value/null encoding for its byte bound. Check proper lists before iteration, validate keys and values before encoding, and reject repeated native keys. Factor the existing type and bound predicates, wire parser and encoders rather than introducing another grammar or another byte-limit calculation. Keep the window command and its existing wire semantics intact.

The preview function never signals a refusal or mutates either argument. The result, including its key strings, value strings, conses and contained lists, is independent of caller-owned mutable data. Use one recursive copy over this small bounded grammar. The live writer uses the preview result as its owned immutable record and replaces the slot only for an unequal, legal result. Neither the caller's patch nor an exposed result can alter live state later. Read access returns a detached copy and does not expose the internal mutable accessor. The snapshot path may share the owned record because the WM replaces that record as a whole, and no public result aliases it.

At the command boundary, reuse `attributes` as the socket parameter type. It parses JSON into the existing `attribute-payload`; wire parse failure is `bad-arguments` and posts nothing. The context command also accepts a native alist in a direct Lisp invocation. `defcommand` defines an ordinary Lisp function; parameter validation is not inherited by that call. Normalize the parsed payload's map or native alist and use `checked-merge-attributes` before the first mutation. A validation/merged-bound failure is one refusal on the WM thread (a warning and NIL in Lisp, `refused` on the socket), with no slot write or command-induced tidy. No-op writes succeed without slot replacement or change events. Direct Lisp calls accept the existing native context designators (a live context object, its name or positive sequence position); a stale object, unknown name or out-of-range position refuses. The wire's `@id` is resolved using the existing parameter resolver. Use `with-contexts`/membership resolution, not a lookup that can create a named context.

Name the live context slot `extension-record`; its layer accessor `context-extension-record` has a distinct symbol from the facade reader. Keep the raw accessor available only to implementation layers, and one L2 write operation in `src/wm/context.lisp`. The public command `set-context-attributes (designator patch)` uses that operation. The command returns success (T, including no-op) or NIL on refusal, and the wire returns its ordinary command acknowledgement. The reader `orrery.commands:context-attributes (designator)` is a plain Lisp function defined in `src/commands/queries.lisp`. It resolves the same live context and returns the detached record (or a refusal for an unresolved context). It has no command-table entry; the `contexts` query is the wire reader. Access live state through `call-in-wm` as with existing context operations; the new reader and setter guard the WM thread before resolving the designator, using the existing `check-wm-thread` available to implementation layers. The pure preview needs no WM. Example for config:

```lisp
(call-in-wm
 (lambda ()
   (set-context-attributes (current-context) '(("project" . "orrery")))
   (context-attributes (current-context))))
;; => (("project" . "orrery"))
(call-in-wm
 (lambda ()
   (set-context-attributes (current-context) '(("project" . nil)))))
```

Export the two facade operations and pure preview; keep the context's unchecked slot accessor internal to implementation layers. The existing `set-window-attributes` wire command remains supported as before; its direct Lisp function still takes an `attribute-payload` from the existing parser. Document this difference in `docs/configuration.md`. Native alist parity for windows is deferred to IMP-221. This choice settles DEC-417 and DEC-421 without requiring a new command-table path.
<!-- doctrine:section sec-3 -->
## Context lifetime, query and events

A sequence context is blank when it has no name, windows, embeds or extension attributes. Add the attribute test to `context-blank-p` and leave `tidy-sequence` as the single decision about collection and replacement trailing blank. A context with a nonempty record may have no other content and still be occupied. `close-context` removes a sequence context and its record even when occupied, under its existing rules. Overlay contexts (pin and pads) remain outside sequence tidy. Their attributes use the same representation, read and write contract (DEC-414–416, SPEC-003, REQ-053).

After a real attribute write, apply the ordinary context tidy logic. This preserves the invariant immediately for callers doing more work in the same manage sequence. An attributed trailing blank becomes occupied, so tidy appends a fresh blank with a fresh id. An otherwise empty context whose final attribute is cleared becomes blank. Tidy keeps it if last or current, collects it otherwise; switching away from a retained current blank allows later collection. Named contexts, contexts holding windows or embeds, and overlays retain their existing lifetimes. Explicit close of a sequence context remains decisive. A refused or no-op write itself causes no tidy operation; the WM's normal manage cleanup still runs and may settle unrelated work.

| Before write | Result of deleting the last attribute |
|---|---|
| Sequence, named or with windows/embeds | Retained, with empty attributes |
| Sequence, otherwise empty and current | Retained as current blank, collectible after leaving it |
| Sequence, otherwise empty, neither last nor current | Collected |
| Pinned or pad | Retained under existing overlay rules |

Add `attributes :attributes` to `context-item` and the `contexts` field declaration in `src/commands/queries.lisp`. The default query gathers the ordinal sequence exactly as today, including its last blank. The picker line remains `name position id`; attributes are encoded as a JSON object with verbatim keys, and an empty object is `{}`. `contexts` also accepts an optional `context` designator, resolving to a single live member of any role. It returns one item of the same shape; an overlay has null position and recency, false current, and its own windows and embeds. An unresolved designator refuses. The wire `@id` still uses existing identity resolution; numbers select sequence positions only. Native `contexts` calls return a list of plists, with independently owned attribute records, so config can enumerate without layer-package exports. Guard native query calls with `check-wm-thread` before accessing the live sequence or resolving a target.

The event schema's common context item gains the field `attributes :attributes` in `*event-table*`; `context-fact` supplies it from the immutable live-context facts. This covers snapshots (all roles), current, focus, layout and membership references, and opened, closed, renamed and switched events. Add `context_changed` carrying the context item. Its trigger is a value change of attributes for a context present by id in both snapshots. Use the existing `contexts-differing` / `context-events` comparison, following the `window_changed` precedent. A rename alone triggers only `context_renamed`. If both fields change they emit their respective events; place `context_changed` after `context_renamed` and before `contexts_reordered` in `change-events`. Creation uses the new context facts in `context_opened`, collection uses old facts in `context_closed`. Thus a write to the trailing blank reports the new blank before the change to the attributed existing context; clearing an otherwise empty noncurrent context reports its close, with no intermediate changed event. Snapshot comparison suppresses equal record writes and refused writes (DEC-415, DEC-304).
<!-- doctrine:section sec-4 -->
## Snapshot, saver and restart format

Live and saved contexts inherit `context-facts` in `src/model/restart-state.lisp`. Add a read-only attributes field there (empty NIL). The live context owns the current immutable record and `state-snapshot` gathers it by immutable reference for every context in `all-contexts`. `context-facts-equal-p` compares attributes by EQUAL. Both `same-saved-state-p` (saver filter) and `snapshot-equal` (publish filter) already traverse that comparison; adding it there makes a metadata-only write visible to both and a value-equal record invisible. Keep these comparison points shared. The socket call/request-manage/mailbox path and the WM's cleanup already invoke `publish-state`; REPL callers use the same manage boundary. The saver and event subscribers need no separate notifications (ADR-002, DEC-196).

Raise `+restart-state-format+` from 12 to 13 and extend `restart-format-readable-p` through format 13 from its existing lower bound of 8. Each encoded context has the attributes key, including a NIL record:

```lisp
(:id "sprry58" :role :sequence :ordinal 1 :name "work"
 :policy nil :visited t :floats-shown t :style nil
 :attributes (("project" . "orrery") ("tools" "emacs" "ghostty"))
 :tree ... :floating ...)
```

This is a fragment of the saved context form, with tree/floating omitted here for readability. The file stores ordinary data and no executable forms. Add `:attributes` to the context field list and optional-fields list in `saved-context`, following `:style`; omissions in formats 8–13 default to NIL. A present value must satisfy the shared `attribute-record-p` grammar and bounds (deletion markers are illegal in stored records). An invalid value, repeated field or malformed shape follows existing whole-file refusal before state installation. The validator accepts records whose keys are distinct but whose input order is arbitrary. After validation, canonicalise each decoded context's record by applying `merge-attributes` to NIL and the validated record, so the decoder stores a string-key-sorted record before it builds saved facts. This uses the existing merge sort and makes even a restored unsorted record canonical before the first snapshot. Subsequent empty/equal writes therefore cannot trigger a change merely by sorting it. The encoder always emits the field even if empty. Header validation and file size/depth limits remain the existing SPEC-004 and REQ-055/059 mechanisms.

Every explicit constructor/reconstruction carries the record: decoder's `make-saved-context`, the `partitioned-contexts` demotion constructor (role/ordinal change), `build-saved-context` installing saved facts into a new live context, and `state-snapshot` creating live facts. New contexts start empty through the normal constructor. Demoting a tagged overlay to the sequence preserves its record and makes an otherwise empty demoted context occupied under DEC-414. A context's identity and attributes travel together across a restart, including when some windows failed to survive; ordinary tidying happens after the restore. Snapshots remain immutable across future writes and encode/stream on their existing threads. DEC-418 covers this format and backward compatibility; there is no extra migration step.

The hold remains significant: init loads before restore installs saved contexts (REQ-057). The saver publishes nothing while restore is pending. Treat configuration declarations as declarations; perform association commands after hold release.
<!-- doctrine:section sec-5 -->
## Project association promotion

The project prototype in `~/.config/orrery/projects.lisp` uses a weak map of live contexts to project ids. Remove that storage and its reaches into layer packages. It becomes an ordinary client of the public facade, with `project` as its owned key, a string id of a local registry entry. Non-string values, unknown ids, absent associations and nonexistent roots resolve to the existing launcher defaults. Inspection may still report an unknown string id. Keep project declarations, active-project filtering, registry and root resolution in config. A generic attribute can hold other values; only the config interprets this key.

Use `context-attributes`, `set-context-attributes` and the native alist contract for `current-project-id`, `associate-project` and `clear-project`. Association replaces only the project key; clear deletes only it. Use `contexts` plists to enumerate project contexts (read each `:attributes`, name and id), preserving the project's picker line. Export the already existing `trailing-context` and `sequence-context-p` readers and add their `check-wm-thread` guards, as `current-context` does; they serve on-demand setup's context creation and overlay refusal without exposing layer-package names. Export `checked-merge-attributes` for pure preflight (DEC-421). Continue wrapping compound operations in `call-in-wm`.

Preflight all proposed setup pairs before the first change. Reuse existing duplicate-name, active-id and sequence-membership checks, and call `checked-merge-attributes` with the live context's detached record or NIL for a planned new context, and a patch for just the project key. Treat its second value as the problem; a deletion resulting in NIL is successful. Preflight a new context requested by `create-project-context` against NIL, before switching to/creating that name. A failed validation signals a refusal before any creation, rename, switch or attribute write. Because setup names are unique, each existing context is checked at most once. New contexts begin with empty attributes, and a fresh trailing blank is supplied by the usual sequence rules. In the same WM call, after every check succeeds, apply the existing naming/creation operations and invoke the supported setter on the resolved contexts. No other mailbox command interleaves between checking and applying the batch; each pair's merge has the result already checked. Unrelated keys survive. The user may rerun the declaration command, which remains on demand and is not invoked automatically during the restore hold (DEC-419).

The core must be deployed before switching the personal config to its new names. Migrate `projects.lisp` and update `PROJECTS.md`, including the loss of old transient weak-map associations and the option to recreate them manually or through setup. Preserve the local registry, command names, keymap bindings, and launchers. The config is managed under AGENTS.md; load it into the actual session only at the user's direction. Future promotion of registry or launcher facilities is separate work.
<!-- doctrine:section sec-6 -->
## Verification and evidence

Apply DEC-420 and STD-001–005. Use the existing unit suites and fixture builders for the record, lifecycle, socket, event and restart shapes, and a fresh-process test for the real save/restart composition. Tests own their config, registry data and state/socket paths; no test reads personal config.

| Witness | Behaviour to demonstrate |
|---|---|
| Pure record and preview | Native input with strings, arrays and NIL deletions matches JSON grammar and byte semantics; reject invalid/dotted/circular structures, duplicate native keys, empty values, multibyte payload/record overflow and a native string containing a surrogate (also inside a list and in the old preview record) as a problem result rather than an encoder error. Test exactly 32 keys and 8192 bytes, an excess of each, delete-only payload counting, unrelated-key retention, and the distinction between empty success and refusal. Retain window writer/JSON tests. |
| Facade and command | Use real `set-context-attributes`, `context-attributes` and public preview. Assert true success including empty/no-op, native malformed input/refused merge leaves the record intact, stale contexts refuse, and mutating the original caller patch or returned alist (including strings and list entries) cannot alter the owner or previously taken snapshots. Pin new facade exports in both directions. With a running WM, direct off-thread `trailing-context`, `sequence-context-p`, `contexts`, and the native context attribute reader and setter must signal the thread guard before reading/changing state; the same operations through `call-in-wm` succeed. |
| Context lifetime | Attribute an unnamed trailing blank; a new trailing blank appears, and the attributed context survives switching and reordering without windows. Clear last key on a current or noncurrent otherwise empty context, then verify the retain/collect cases. Explicitly close an attributed context. Named/window/embedded contexts and overlays retain attributes through normal operations and unaffected lifetimes. |
| Query and wire | Use socket requests and the normal `orrery` CLI to set, merge, delete and query by existing designators; default sequence results/order and picker lines stay unchanged. Verify empty object, verbatim keys, targeted overlay reads with null sequence fields, all-role events; bad payload gives bad-arguments, record overflow and missing context give refused. |
| Events and publish | Starting from an identical settled snapshot, change only an attribute record. Feed emits one `context_changed` for the retained id; combined rename/reorder and attr change preserve lifecycle order. Test open-and-change and clear-and-close via the actual tidy path, no intermediate event for collected contexts, all shared context references carry attributes. No-op/refusal does not create a change event. Wait for observed events or a subsequent known event as a barrier, never a guessed silent delay. |
| Format and restore | Test format 13 encoding with explicit field for every role, absent attribute default under formats 8–13, whole-file refusal for invalid or out-of-bound context record, demoted overlay record preservation, and stable context id, attributes and blankness after restore. Decode/restore a valid deliberately unsorted context record, confirm canonical order in facts and the live reader, and after initial publication and save settle, apply an empty patch at the public operation: record equality, slot identity, the publish/saver comparison and event diff witness no record replacement, save or context_changed. Include metadata-only difference in saved and snapshot comparisons. Existing formats/readability and window restoration stay tested. |
| Project setup example | With fixture registry data, resolve a string project id, report absence/unknown/non-string as no resolved working directory, and preserve other keys on clear/setup. Exercise a full record and invalid project id to show preview failure before any setup context creation or mutation, and new-context preflight against NIL. |

The real external witness belongs in the existing `session-script` integration suite. Use its fixture config-home, isolated runtime/state directory and headless river process. Extend the existing session launcher support for two fresh Orrery Lisp processes, leaving the same river and session identity alive (precedents `launch-session` in `t/headless.lisp` and `a-kill-recovers-recent-state` in `t/session-script.lisp`). The fixture init defines a registry and small facade-backed association/resolution command or query, supplies a complete test-owned configuration, and reports its process id and display. Each fresh process loads this fixture; the fixture declares no automatic project association.

First create a named context and wait for its initial state to be saved; capture its id. Subscribe and await the initial snapshot. Perform a metadata-only association through the public control/facade path; verify its event and poll the actual state file until that same id has its new project attribute, without another state-changing command. After the state-file witness, send the ordinary `quit` command (not `exit-session`) and wait for the first PID to exit and its control-socket path to disappear. River stays alive. Then launch a fresh process with the same display, session/runtime directory and a separate PID, allowing bounded retry while river releases the old WM binding, as the existing restart fixture does. A stale control path is never silently adopted by a server; the clean quit makes its release observable. Wait for restore settlement and read restored attributes by stable id. Switch to that restored context and ask the fixture resolver to report the directory from the restored project attribute. Assert the expected test directory, and check unassociated/unknown/invalid-root cases in the fixture. This proves the saver and restore across real process boundaries; the instance that produces the result had no previous in-memory project association. Ensure cleanup on failure and use bounded/event-based waits for process, socket, state and event readiness. The fixture resolver exercises the generic integration contract; after deployment, the actual personal config migration is also checked with the operator against a real association/launch (live verification at the user's direction).

Run the applicable integration suites (including the process witness), `just gate` (unit, Luau and zero-warning lint) and `just perturb` (the default-perturbation run of unit and integration). No shipped default is expected to change; if one does, the perturbation inventory must cover it (POL-001/002, STD-001).
<!-- doctrine:section sec-7 -->
## Code impact and governing deltas

The design-target paths are the existing implementation files and test/doc surfaces below, including the one new fixture init. Keep the current command-table, manage, saver and CLI transport implementations in service.

| Path | Intent |
|---|---|
| `src/model/attributes.lisp` | Generalize owner wording and share pure native/wire validation, payload encoding, bounded preview and detached-copy logic. |
| `src/wm/context.lisp` | Owned `extension-record` slot, one WM writer, blank predicate, common retention/membership checks and guards on newly exported context readers. |
| `src/commands/commands.lisp` | New socket/native command through existing context and attribute parameter types. |
| `src/commands/queries.lisp` | Facade reader, query item field and optional targeted context lookup. |
| `src/model/restart-state.lisp` | Added context facts, version, optional validated field, equality, demotion and encoding. |
| `src/wm/restore.lisp` | Copy field in restore build and gather in snapshot across roles. |
| `src/model/events.lisp` | Shared context fact shape and change event. |
| `src/packages.lisp` | Layer and facade exports; validated merge, reader/setter and two existing context readers, distinct layer accessor and WM-thread guard available to commands. |
| `t/attributes.lisp`, `t/fixtures/attributes.lisp` | Shared record boundary, validation, copy and preview witnesses. |
| `t/context.lisp`, `t/commands.lisp`, `t/control.lisp`, `t/control-headless.lisp` | Context lifecycle, native command/facade, wire validation and targeted/default query witnesses. |
| `t/events.lisp`, `t/events-headless.lisp`, `t/fixtures/events.lisp` | Shared context expected facts, change derivation and event delivery/ordering. |
| `t/restart-state.lisp`, `t/restore.lisp`, `t/restart-headless.lisp`, `t/fixtures/restart-state.lisp`, `t/fixtures/restore.lisp` | Codec, compatible fixtures, snapshot/equality and live rebuild/demotion. |
| `t/layers.lisp` | Curated facade and command exports. |
| `t/session-script.lisp`, `t/headless.lisp`, `t/fixtures/config-homes/project-attributes/orrery/init.lisp` | Fresh-process restart integration with shared session launch support and explicit fixture config. |
| `docs/control-socket.md`, `docs/contexts.md`, `docs/configuration.md`, `docs/session.md` | Wire query/write/event data and examples, new blank rule, public Lisp API and version 13 compatibility. |

External config deliverables (outside repository selectors): `~/.config/orrery/projects.lisp` and `~/.config/orrery/PROJECTS.md`. Core deployment precedes the config switch; any live-session reload needs the user's direction.

Normative deltas for reconciliation: SPEC-001's attribute contract, query shape and context event vocabulary (REQ-020 and REQ-026); SPEC-003's context facts, blank definition and lifecycle rules (REQ-053; DEC-414/415); SPEC-004's saved fields, format/readable range, malformed validation and equality/rebuild (REQ-054/055/057/059; DEC-418); SPEC-005's facade extension surface (REQ-060; DEC-417/421). PRD-003 governs prototype promotion and PRD-001 governs external control and surviving restart (REQ-039). DEC-169–173 retain their window contract; DEC-414–421 shape the context facility and promotion. ADR-002/003/005 remain the ownership and model boundaries. The approved scope defines excluded occurrence/container metadata, project-specific core policy, River protocol, binding and arrangement changes. All eight design inquiries are resolved in the accepted records.
