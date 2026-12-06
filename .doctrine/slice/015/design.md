<!-- doctrine:section sec-01 -->
## Overview

A window can carry a record of **attributes**: a small map from an integration's
own key to a string, or a list of strings. A program that starts a window can
mark it — `project=acme`, `role=editor` — so that it can later find that window,
or act on it, without orrery having to know what the mark means. The record is
orrery's own state; river knows nothing about it.

The seam exists because several tools write the same window for different
reasons: a launcher tags what it started, a project switcher tags what belongs
together, a future window rule reads the tag (IMP-033). umbriel's IPC offers the
same affordance, which is why the orrery launcher will use it from the first day.

Nothing inside orrery reads an attribute. There is no drawing change, no default
binding, no persistence, and no event: a window's record dies with the window.
This slice is the storage, the one command that writes it, and the one field
that reads it back.

Because the shipped client knows no commands and no flags (DEC-119), the payload
arrives as one string holding a JSON object:

    orrery set-window-attributes @12 '{"role":"editor","target":["1","2"]}'
    orrery set-window-attributes @12 '{"project":null}'      # delete that key
    orrery --json windows | jq '.[] | select(.attributes.project == "acme")'

<!-- doctrine:section sec-02 -->
## The record on the window

### What it is

`window` (`src/wm/wm.lisp:6`) gains one slot:

    (attributes nil)     ; a sorted alist of key string to value, or nil for none

A value is a string or a list of strings:

    (("role" . "editor") ("target" . ("1" "2")))

An alist, not a hash table, for three reasons: it copies in one pass, it compares
with `equal` in a test without a helper, and it has an order we control. The
order is **sorted by key**, which is what makes the record canonical: the same
set of attributes has one representation whatever sequence of writes produced
it, so a test can assert on the map itself and a reader can see a record as a
sorted list of tags.

The order a payload names its keys in is not observable and is not promised.
A JSON object reaches the parser as a hash table (`com.inuoe.jzon:parse` returns
one, and the encoder builds the same thing at `src/model/control.lisp:308`), so
document order is already gone before orrery could use it, and a merge that
claimed to follow it would be asserting something it cannot know.
Keys are strings and are never interned. A record keyed by keywords would intern
one symbol per key some client invents, in orrery's package, and symbols are not
collected — a careless launcher would grow the image for the life of the session.
Strings are what the wire carries and what a rule will compare, so a symbol
between them buys nothing and costs permanence.

The slot is mutable, like `title`: the record is state orrery owns and a caller
changes (DEC-100, refined — see § Code impact and governance).

### Lifetime

The record belongs to the window: created with it, lost with it. No persistence
across restarts, no resurrection after a relaunch. Anything else needs an
identity for "the same window as last time", which orrery does not have and this
slice does not invent. That is worth one test rather than one paragraph: a
record survives a tree edit and a context move, because the window object is the
same object, and that is the cheapest honest proof that the record is the
window's and not the layout's.

### The merge

A write is a merge, not an assignment (DEC-169):

    (merge-attributes old payload) -> new

`payload` is the payload's **map**: an alist, not the struct (§ The write), of
key to value, or key to nil — the delete marker, and the only value the parse
ever turns into NIL. Keys it names keep their value, keys it deletes are
removed, and the result is sorted by key. A payload naming no key returns `old`
itself, so `{}` is a no-op that succeeds rather than a refusal that puzzles a
caller whose launcher built the object programmatically.

The parser converts JSON `null` to that delete marker; its token handling is
specified once in § What a payload may be.

The merge is pure and lives in L1 (`src/model/attributes.lisp`): two maps in,
one map out, no WM state read, so it is tested without a compositor. Two writers
naming different keys compose; two naming the same key take the later write,
which is the only rule a last-writer field can have.

<!-- doctrine:section sec-03 -->
## The write

### The command

    (defcommand set-window-attributes ((window window) (attributes attributes))
      "Merge ATTRIBUTES into WINDOW's record.
    ATTRIBUTES is JSON text: an object of key to a string, or to an array of
    strings. A key sets its value and a null value deletes the key. Keys are
    1-64 characters from A-Za-z0-9._-/; strings are 1-256 characters, arrays
    contain 1-16 strings. Each payload and resulting record has at most
    32 keys and 8192 UTF-8 bytes of compact serialized JSON."
      (write-window-attributes window attributes))

DEC-109 gives it a name in the one namespace. It is a plain verb-noun pair with
no shared prefix, because there is no second attribute command for it to be
grouped with.

The first parameter is the existing `window` type, so a picker line (truncated
at its first tab) or `@12` both work, and an id naming nothing is `refused` by
`id-resolver` (`src/commands/commands.lisp:379`) with no new code. The second is
new.

The docstring is load-bearing, not decoration. The client knows no types and no
flags (DEC-119), so `orrery commands` — which publishes each entry's `:doc`
(`src/session/command-table.lisp:274-281`) — is the only place a caller can learn
what to send. The grammar therefore lives there and not only in this document.

### Where the parts live

    src/model/attributes.lisp   attribute-payload, its map accessor, merge-attributes
    src/model/control.lisp      parse-attributes, encode-attributes and the value
                                encoder, within-record-bounds-p

Merge goes in `attributes.lisp` because it is a decision about maps and knows
nothing of JSON. Parsing, encoding and encoded-size checks stay in
`control.lisp`, beside its existing `json-array-p` and `encode-reply`. This is
an ownership boundary, not a restriction on forward function calls.

Add the new helper block after `encode-reply`, at the end of `control.lisp`.
`encode-field` can call the later `encode-attributes` definition: within-file
forward function calls do not inherently warn. The lint script counts genuinely
undefined names after the whole compilation (`scripts/lint.lisp:4-6`); it does
not require textual definition order. `attributes.lisp` precedes `control.lisp`
in ASDF so its payload struct is available to the parser. The dependency runs
one way: nothing in `attributes.lisp` calls into `control.lisp`.

`attribute-key-p`, `attribute-value-p` and `payload-within-bounds-p` are internal
parser helpers. `attribute-object-within-size-p` is a shared internal helper for
the payload and record checks (§ What a payload may be). None needs an export.

### The payload type

    (define-parameter-type attributes :parse #'parse-attributes)

`validate-request` runs the parse on the socket thread, before the WM thread is
touched (`src/model/control.lisp:244`), so a bad payload answers `bad-arguments`
naming the parameter, and nothing is posted to the WM thread. There is no
`:resolve`: the payload names no WM object, and resolving it later would only
delay the same error.

A successful `(parse-attributes value)` returns an `attribute-payload`; an
invalid argument returns NIL:

    (defstruct attribute-payload (map nil))

Not `window-attributes`: that name belongs to the `window` struct's own accessor
for the slot above, and `orrery.commands` uses both `orrery.model` and
`orrery.wm`, so two exported symbols of one name would clash at definition.

The wrapper is not decoration. `parse-arguments` reads NIL from a parse as "did
not parse" (`src/model/control.lisp:216-226`), and `{}` is a legal payload with
an empty map: an alist return would make a no-op indistinguishable from a
malformed request and refuse it. A struct is never NIL, so `{}` is accepted.

A non-string argument returns NIL before anything else runs. The wire admits an
integer argument for a string parameter (`src/model/control.lisp:151-156`), and
handing that integer to the JSON reader would signal outside the handler `answer`
installs around a call, so the reply would be `internal` rather than
`bad-arguments` — the same defect as backlog item IMP-085, defended here in this
one parser rather than fixed for every string parameter.

### What a payload may be

| part | rule | checked by |
|---|---|---|
| the argument | a string holding a JSON object | parse |
| a key | 1–64 characters from `A-Za-z0-9._-/` | parse |
| a value | a string of 1–256 characters, or an array of 1–16 of them | parse |
| `null` | a delete, not a stored value | parse |
| one payload | at most 32 keys, at most 8,192 UTF-8 bytes of compact JSON | parse |
| the window's record | at most 32 keys, at most 8,192 UTF-8 bytes of compact JSON | the funnel |

The character set is what a future rule can match and what a shell carries
unquoted; dots and slashes let an integration namespace its keys
(`org.acme/project`) without orrery enforcing a scheme. Numbers, booleans,
nulls inside arrays and nested arrays are refused rather than coerced: a value
is what a caller will match a string against, and accepting `2` where `"2"` was
meant would make the JSON and the record disagree about what a value is.

jzon reads `null` as the **symbol** `NULL` and `false` as NIL. The parser tests
`(eq value 'null)` and converts it to a NIL cdr in the payload map; it rejects
NIL (`false`) as a value. Empty arrays are also invalid. Thus only a deletion
can produce a NIL cdr. A `(null value)` test would delete on `false` instead.
The payload map is an alist with no ordering guarantee; only the merge's result
must be sorted by key.

The last two rows are the same bound applied twice, and they cannot be one check.
A payload of one key added to a record of 32 is legal in itself and illegal in
its result, and the socket thread cannot see the record. So the parser bounds
what it is given, and the funnel bounds what the window holds.

The size unit is **8,192 UTF-8 bytes**, as the user clarified for DEC-172.
`attribute-object-within-size-p (object)` measures a jzon object with:

    (<= (length (sb-ext:string-to-octets (encode-reply object)
                                        :external-format :utf-8))
        8192)

`encode-reply` uses jzon's compact writer (`src/model/control.lisp:419-421`);
the socket uses the same UTF-8 conversion (`src/session/control.lisp:224`).
The limit includes JSON punctuation and escaping, but not the enclosing reply,
request string quoting or newline. It does not count Lisp characters.

`payload-within-bounds-p (object)` checks the parsed object's key count and
calls this size helper **before** normalizing deletion tokens. JSON `null` must
still serialize as `null`, not the empty array the record encoder would make
from a NIL cdr. `within-record-bounds-p (map)` checks the merged alist's count
and calls the same size helper on `(encode-attributes map)`; that map has no
delete markers. This shares the byte measurement without confusing the two
value domains.

Whitespace and alternate escapes in the argument are normalized by parsing and
compact reserialization. The raw request line remains independently subject to
DEC-121's transport limit: an excessively padded request can hit that limit even
when its decoded attribute object fits. No transport-limit exemption is promised.

DEC-172 says every size violation is `bad-arguments` from the parser. That
cannot hold for the record's own bound, and this design splits it: a payload
violation is `bad-arguments` (socket thread, nothing posted); a record violation
is `refused` (WM thread, nothing changed). The sentence is amended at reconcile.

### What a caller learns when it is refused

`bad-argument-error` formats "`name`: expected `type`, got `value`"
(`src/model/control.lisp:202-208`), and here both the parameter's name and its
type are `attributes`, so every payload failure reads *attributes: expected
attributes, got "…"* with the payload echoed in full. It cannot say which rule
broke: `parse-argument` returns NIL with no channel for a reason
(`:211-226`). That is a limitation of the parameter-type contract, not of this
design, and widening the contract is not this slice's work — it is recorded as
IMP-086. What this design owes the caller instead is the docstring above, which
states every rule the message cannot.

### The funnel

One function owns the write (DEC-173):

    (defun write-window-attributes (window payload)
      "Merge PAYLOAD's map into WINDOW's record, or refuse it whole."
      (let ((new (merge-attributes (window-attributes window)
                                   (attribute-payload-map payload))))
        (if (within-record-bounds-p new)
            (prog1 new (setf (window-attributes window) new))
            (refuse "orrery: window's attributes exceed 32 keys or 8192 UTF-8 bytes"))))

`refuse` is a warning carrying a refusal (`src/model/control.lisp:13-15`): it
returns NIL and does not unwind, so the store must be on the branch that returns,
not after a guard. `perform-call` muffles the warning and reports `refused`
(`:273-291`). The command's Lisp function returns the funnel's value, but the
command reply does not expose it.

The funnel checks before mutating. On success it stores and returns the new map;
on refusal it leaves the record unchanged and returns NIL. Tests write through
the command/funnel and inspect `window-attributes`, or query `windows` over the
wire. The funnel is not a read API; its return is available for a future caller.

The funnel takes no `wm` today because it reads nothing from it, and an unused
required argument is a style warning POL-001 fails on. When IMP-008's feed lands
it takes the `wm` and broadcasts from here — one parameter, one line, one call
site, which is what DEC-173 buys.

Nothing else sets the slot. Nothing reads attributes today, so the funnel
publishes no event and triggers no arrangement — a deliberate absence, not an
oversight.

The reply is the ordinary `done` with no value. A caller that wants to see the
result reads the `windows` query, which is also how it confirms the write took.

### Getting out

A merge accepts a misspelt key in silence, and a full record refuses rather than
evicting someone else's tag. The caller's recovery is the read it would have done
anyway: `windows`, then a payload naming the keys to delete. That is one round
trip more than a clear verb would be, and it is the price of DEC-172's refusal to
hand any one integration a whole-window clear.

<!-- doctrine:section sec-04 -->
## The read

### The field

`windows` (`src/commands/queries.lisp:43`) gains one field and one item entry:

    (:fields ... (attributes :attributes))
    (list ... :attributes (window-attributes window))

— where that second `window-attributes` is the window struct's slot accessor.

Every item carries an object, `{}` when the window has none (DEC-171). Not
`null`, so `jq '.attributes.project'` composes and a caller never guards the
type; not an absent field, so there is one shape to document.

The item's docstring gains the field, because that docstring is the only description
a caller sees: `commands` publishes each query's `:doc`
(`src/session/command-table.lisp:274-281`), and an item whose shape is only in
a design document is an item a caller discovers by experiment.

The picker line stays `id app-id title`. A dmenu sees the line it sees today, and
a caller that wants to filter on an attribute filters the JSON — which is what
`--json` is for. A map on a line gives a picker text it cannot align, and the
tab-separated line shape admits no nesting.

### The encoder

`encode-field` (`src/model/control.lisp:343`) gains one clause:

    (:attributes (encode-attributes value))

    (defun encode-attributes (map)
      "MAP as a JSON object with its keys verbatim."
      (apply #'json-object
             (loop for (key . value) in map
                   append (list key (encode-attribute-value value)))))

    (defun encode-attribute-value (value)
      "VALUE as JSON: a string, or an array of strings."
      (if (stringp value) value (coerce value 'vector)))

`encode-object` cannot be reused: it snake-cases keys
(`src/model/control.lisp:337`), which is right for field names orrery owns and
wrong for keys another tool chose. `org.acme/Project` must come back unchanged;
a reply that renamed a caller's key would silently corrupt the only thing that
caller cares about. `encode-plain-value` cannot be reused either — it renders a
list as `false`.

The else branch never sees a NIL cdr: the merge has already removed deletions, so
the record holds only strings and lists of strings, and the encoder states that
invariant rather than defending against a shape the store cannot hold.

The object the encoder hands the JSON writer is an `equal` hash table
(`src/model/control.lisp:306-311`), so the order of keys in the reply document
is the writer's hash iteration, not the sorted alist. That is deterministic for a
given map and is not a contract: a test over this field decodes the reply
(`com.inuoe.jzon:parse`) and compares values, and does not compare documents.
The alist's order is what the *test* compares and what the record means.

<!-- doctrine:section sec-05 -->
## Verification

### The merge (`t/attributes.lisp`)

The merge is a decision rather than a mutation, so it is tested as a function:

- a payload sets new keys and the result is sorted by key regardless of payload order
- a payload overwrites a value, keeping the record canonical
- a payload whose value is the delete marker removes that key and leaves the rest
- an empty payload returns the map it was given, unaltered — the `{}` no-op
- applying the same payload twice equals applying it once
- deleting then re-adding a key yields the map a fresh set would (canonical form)
- a payload of 32 keys disjoint from an old record of 32 keys produces 64 keys:
  the pure merge does not enforce the record bound; the funnel refuses that result

### The parse and the reply (`t/control.lisp`)

`t/control.lisp` is the wire tier: it builds requests and decodes replies.

The probe entry this tier needs lives in **its own table**, built in
`t/fixtures/attributes.lisp`, not in `control-table`: `control-table`'s entries
are the listing that `t/control.lisp:637` asserts exactly, and adding a probe
there would redden a test this slice has no business changing. A table without
the `attributes` type leaves `parse-argument` returning NIL
(`src/model/control.lisp:211-214`), so a case run against the wrong table would
answer `bad-arguments` for the wrong reason and prove nothing.

- an object parses to an `attribute-payload` with the expected key/value pairs;
  compare the payload as a map, not by alist order
- `{}` parses, and is not mistaken for a failure (the NIL trap)
- `{"k":null}` yields a payload whose map is exactly `(("k"))`, while
  `{"k":false}` and `{"k":[]}` return NIL — proving normalization, not merely
  parse success
- an integer argument returns NIL (the wire admits one; see § The write)
- exactly 64-character key, exactly 256-character value, exactly 16-value array,
  exactly 32-key payload and a payload at exactly 8,192 serialized UTF-8 bytes
  are all **accepted**; one at 8,193 bytes is rejected
- a multibyte-value payload whose compact JSON is under 8,192 characters but
  over 8,192 UTF-8 bytes is rejected; count the serialized object's bytes in
  the test, independently of the production size predicate
- an equivalent object with different input whitespace has the same size verdict
- a 32-key payload with three-character keys, 30 ASCII string values of length
  256, one of length 222, and one `null` answers `bad-arguments`: independently
  measure its compact JSON as 8,193 bytes. Every other shape bound is legal.
  The wrong path through the record encoder after deletion normalization would
  encode `null` as `[]` and measure 8,191 bytes, falsely accepting this payload
- each of these answers `bad-arguments`, naming `attributes`: text that is not
  JSON, a JSON array, a JSON string, a number as a value, a nested array, a key
  of 65 characters, a key holding a space, a value of 257 characters, an array
  of 17 values, a map of 33 keys, a map over 8,192 serialized UTF-8 bytes
- one request with two string arguments — `["@12", "{\"role\":\"editor\"}"]` —
  answers `done`, and the `windows` reply then carries the object, decoded
- a key `org.acme/Project` round-trips unchanged — the test that fails if the
  encoder is ever swapped for `encode-object`
- a list value comes back as a JSON array, and a one-element list as a
  one-element array rather than a bare string
- an attribute-less window's item carries `{}`, not `null` and not an absent key

### The command (`t/commands.lisp`)

`defcommand` expands to a plain function, so the command tier's argument is an
already-parsed `attribute-payload`: it is made with `(parse-attributes "…")`
rather than a constructor, which keeps the export list honest and exercises the
path a real request takes.

- after the command writes through the funnel, `window-attributes` holds the merge
- a second write of another key leaves the first in place
- a write to a window that has no record creates one
- two writes that together exceed the record's bound go through
  `perform-command`, which captures `:refused`, and separately compare the
  window's map with its pre-call value. `is-refused-unchanged` checks contexts
  only (`t/fixtures/command-table.lisp:105-116`), not attributes. Cover both a
  33rd key and two individually legal multibyte writes whose merged JSON
  exceeds 8,192 bytes **without** exceeding 32 keys or 8,192 characters.
  Use 32 three-character keys, each holding 128 `é` characters, split into two
  16-key writes: independently verify each payload is 4,241 bytes and the merged
  JSON is 32 keys, 4,385 characters and 8,481 bytes. The first succeeds; the
  second answers `:refused` and leaves exactly the first write's map unchanged.
  These controls prevent key-count refusal from masking missing byte checks,
  and ensure a character-count implementation would wrongly accept the merge
- a record survives a tree edit and a context move, and the window's id is the
  same object afterwards — the locus test the scope asked for

### Over a real socket (`t/control-headless.lisp`)

Shipped entries, run through the socket, with a table the test builds from
`table-of` (`t/control-headless.lisp:16`) over entries from `shipped-entry`
(`t/fixtures/command-table.lisp:8`). `table-of`'s own type list gains
`"attributes"`: `find-type` must resolve the new parameter type, or every request
naming it answers `bad-arguments` for the wrong reason and the test proves nothing.

- `set-window-attributes` answers `done`, and a following `windows` request
  reports the attribute
- set `k` to a string, write `{"k":null}`, then query `windows`: `k` is absent
  and deleting the last key leaves `{}`; this catches a leaked `NULL` token
- a payload that is not an object answers `bad-arguments`
- a `set-window-attributes` naming an id no window has answers `refused` with
  "no window has id" — the headless tier is where the shipped `window` type and
  its `id-resolver` (`src/commands/commands.lisp:379`) actually run;
  `t/commands.lisp` types every parameter `live`, so no resolver is consulted there

And one end-to-end pair through `bin/orrery` in the integration harness
(`ORRERY_CLI`, `justfile`): write a record, then see it in
`orrery --json windows`.

Each tier names the wrong implementation it rejects in a `;; rejects:` line, as
the neighbouring query tests do (`t/control.lisp:773`, `:832`).

### What does not change

No rendering, no plan, no default binding, no config key, no perturb row. The
default-perturbation run (POL-002) must be green exactly as it stands, and its
staying green is evidence that the change is confined to the control surface.

<!-- doctrine:section sec-06 -->
## Code impact and governance

### Code impact

| path | change |
|---|---|
| `src/model/attributes.lisp` | new: `attribute-payload` and its map accessor, `merge-attributes` |
| `src/model/control.lisp` | `encode-field` gains `:attributes`; adds `parse-attributes`, `attribute-key-p`, `attribute-value-p`, `payload-within-bounds-p`, `attribute-object-within-size-p`, `encode-attributes`, `encode-attribute-value`, `within-record-bounds-p` |
| `src/wm/wm.lisp` | `window` gains the `attributes` slot; adds `write-window-attributes`, the funnel |
| `src/commands/commands.lisp` | adds the `attributes` parameter type and `set-window-attributes` |
| `src/commands/queries.lisp` | `windows` gains the field and the item entry, and its docstring gains the field |
| `src/packages.lisp` | `orrery.model` exports `attribute-payload`, `attribute-payload-map`, `merge-attributes`, `parse-attributes`, `within-record-bounds-p`; `orrery.wm` exports `window-attributes`, `write-window-attributes`; `orrery.commands` exports `set-window-attributes`; facade docstring notes the changed struct layout |
| `orrery.asd` | lists `attributes` in the `model` module **before** `control`, which parses and encodes it; lists `t/attributes.lisp` and `t/fixtures/attributes.lisp` in the test tree |
| `t/attributes.lisp` | new: merge behaviour |
| `t/fixtures/attributes.lisp` | new: dedicated table with the `attributes` type and probe entry; does not modify `control-table` |
| `t/control.lisp`, `t/commands.lisp`, `t/control-headless.lisp` | behaviour as in § Verification; control wire tests use the dedicated fixture table; headless `table-of`'s type list gains `"attributes"` |

The encoders, key/value predicates, payload-bound predicate and shared object-size
predicate are internal to `orrery.model`. Only `within-record-bounds-p` needs to
cross into `orrery.wm`; the parser crosses into the command table.

Nothing in `src/river/`, `src/model/plan.lisp`, `src/model/style.lisp` or the
render path moves: no drawing reaches an attribute.

One path in the table carries more than exports: the `orrery` facade docstring
notes that a slot was added to `window`, as it did for SL-009
(`src/packages.lisp:445-447`). Start a fresh image rather than relying on reload
across a changed struct layout.

### Governance

| source | how it binds |
|---|---|
| ADR-002 | the slot is touched only on the WM thread; the command body runs there, and `call-in-wm` (`src/session/session.lisp:186`) is how it gets there |
| ADR-003 | parse and merge are pure L1; the write is a thin L2 command; no protocol code is involved |
| DEC-100 | a refinement is owed: the window struct now holds orrery's own per-window state, not only what river last sent. Recorded at reconcile |
| DEC-109 | one namespace: `set-window-attributes` is a command, not a new verb family |
| DEC-119 | the client is untouched — one positional string argument, no flags, no per-command knowledge |
| DEC-121 | parse on the socket thread, resolve on the WM thread, fixed error names; the payload sits far inside the 64 kB line |
| REQ-020 | revised from querying to writing, with the criterion that carries it: a script sets `project=acme` on a window by id, and `orrery --json windows` reports it; the record survives a tree edit and a context move |
| SPEC-001 § Control interface | three sentences, not two: the `windows` item gains an `attributes` object (empty is `{}`, never `null`); the command and its grammar — a JSON object carried as the one string argument, the key charset, the value forms, the 32-key and 8,192 UTF-8-byte bounds, merge and null-delete; and the two error names, `bad-arguments` for a payload and `refused` for the record and for an unknown window |
| DEC-172 | size unit clarified by the user's assent to 8,192 UTF-8 bytes. Reconcile its all-errors-in-parser sentence with the record-bound refusal; replace insertion order and document-equality claims with the sorted record and unpromised wire order; remove the blanket no-truncation claim because the raw request envelope has its own transport limit |
| DEC-173 | one funnel, no `wm` parameter until the feed needs it; adding it then is one parameter and one call site |
| QUE-002 | answered for reads and now for writes; the feed stays IMP-008's |
| STD-001/002/003 | fixtures supply their own config; tests state behaviour; shared helpers live in `t/fixtures/` |
| POL-001/002 | compile/lint with zero warnings, including style and deferred undefined-name warnings; the funnel takes no unused argument; the default-perturbation run stays green |
| IMP-085 | the general non-string-argument defect this design defends its own parser against; the fix belongs there, not here |
| IMP-086 | the parameter-type contract cannot say why a parse failed; this design answers the caller with the docstring instead, and widening the contract is that item |
| IMP-033 | the later consumer reads a record through a predicate; nothing here depends on its vocabulary |

### Decisions this design rests on

DEC-169 (a write merges; `null` deletes), DEC-170 (pass-through client; one
positional JSON string), DEC-171 (attributes on `windows`, line unchanged, empty
is `{}`), DEC-172 (bounds, validation, error names, no whole-window clear),
DEC-173 (one write funnel).

### Open points for review

- Whether SPEC-001 should advise a key convention (`org.integration/key`), or
  leave keys wholly to the caller. This design neither enforces nor advises;
  advice is spec's to give.
- Whether the whole-window clear that DEC-172 declines is wanted after all. It
  costs one command and one line in the design; it is not in this slice.

