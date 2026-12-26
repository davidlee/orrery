<!-- doctrine:section sec-1 -->
## What changes, and where the boundary sits

Today a bar's colours follow only its state: focused, active, inactive or
minimised. Config cannot colour a window's chrome by a fact about the window.
The prototype in `~/.config/orrery/classify.lisp` does it by wrapping the
model's internal `frame-colours`, so user code runs inside drawing, once per
bar per draw.

This slice builds the supported way (DEC-491). Three words carry it:

- A **classifier** is a function of a window that config registers under a
  name. It returns a value, one string, or NIL (DEC-495), and as a second
  value its source: what decided.
- A **classification** is a classifier's name with its value on a window,
  written `(state "blocked")`. It is derived in each manage sequence and
  never persisted: nothing of it joins restart state.
- The style's new setting **`:classified`** is an ordered list of entries.
  Each entry names a classification and the colour changes a matching window
  takes.

A fourth word is used below. A **subject** is what a bar or tab stands for: a
window or a container. It is the plan's existing word (`bar-subject`).

### The flow

In each manage sequence (one pass of the WM thread over its state, ADR-002)
a new step, the **derive step**, calls every registered classifier on every
window. Its result goes two ways: the values to each cell's plan, and the
values with their sources to a slot of the WM object that queries read
(DEC-498). When a plan is made, the model lays the matching entries over the
plan's style for each subject and stores the result on the plan. Chrome
reads a subject's style from the plan. Drawing calls no user code.

```mermaid
flowchart TD
  config["config: defclassifier, set-style :classified"]
  registry["classifier registry (WM layer)"]
  style["*style* with :classified (model)"]
  derive["derive step in manage (WM layer)"]
  slot["WM slot: latest derivation, values and sources"]
  inputs["plan-inputs: classifications (values only)"]
  plan["plan: classifications, and a style per subject"]
  chrome["chrome: colours of bars, tabs, borders, rings, shadow"]
  query["queries: windows, classifiers"]
  feed["state snapshot: the event feed"]

  config --> registry
  config --> style
  registry --> derive
  derive --> slot
  slot --> inputs
  style --> inputs
  inputs --> plan
  plan --> chrome
  slot --> query
  slot --> feed
  registry --> query
```

The diagram shows who reads what. Two edges need a word. The plan inputs
read the WM's slot, not the derive step directly: a plan made between
manage sequences, as a command's preview makes one, takes the latest
derivation and calls no classifier. The `classifiers` query reads the
registry, which also holds each classifier's health (disabled or not, its
timings).

### Where the boundary sits

| layer | owns | does not |
|---|---|---|
| config | classifier bodies; the `:classified` list | reach into the model |
| WM (`src/wm`) | the registry; the derive step, its guard and its budget; the latest derivation | read the style's entries |
| model (`src/model`) | the `:classified` setting and its check; the plan's slots; a subject's style; chrome | call a classifier or read a window's attributes |
| commands (`src/commands`) | the two map fields of a window item; the `classifiers` query | call a classifier |

The state snapshot, from which the event feed is made, carries the same two
maps for each window, so an event's window keeps the `windows` query's
fields (SPEC-001).

The model receives plain data: an alist of window to a record of classifier
name to value, both strings. No symbol of a config package crosses into it
(DEC-498).

A classifier's contract is DEC-491's: a function of WM state, no I/O, no
writes. The derive step contains each classifier and times it; it cannot
enforce the contract.

### What a change of fact does

An agent's state is written to its window as an attribute. The write runs in
a manage sequence. The derive step of that sequence classifies the window,
the plan made in that sequence carries a changed style for it, and chrome's
diff gives one `:draw` for each item whose picture changed. The
arrangement still proposes a size, as it does in every sequence, to each
window a target tier's plan places with area and does not suppress
(`arrange-operations`), and each proposal is the one it would
have made without the change: an entry can change colours only, and a colour
is no input to layout (DEC-037). The claim to test is therefore equal
proposals before and after, not their absence.

### What this design decides beyond the records

The inquiry's rulings are DEC-492 to DEC-495 and DEC-498 to DEC-500. Four
points were left to drafting. Each is decided below, by the drafter, from
those rulings and the code, and is marked where it appears:

1. The rising key of an entry is `:rises` (§ The style's `:classified`).
2. The new state is not rolled back with a failed unit, and why (§ The
   derive step).
3. When a query sees an attribute write (§ The derive step).
4. A classifier that fails part-way through its pass gives no window a
   classification in that sequence (§ The derive step).

One more point had no ruling and is also the drafter's: how an entry writes
a border's, a ring's and the shadow's colour without their sizes (§ The
style's `:classified`).

### Out of scope

Layout keyed on a classification; sizes; matching on anything but a
classifier's value; correlation of windows with processes (RFC-013); the
facade readers of ISS-082 other than `window-attribute`; classifiers off the
WM thread. `slice-056.md` gives the reasons.

<!-- doctrine:section sec-2 -->
## The classifier kind

A classifier is the seventh kind of extension point under DEC-223. DEC-500
fixes its form, its registry and its listing. Orrery ships no classifier.

### The defining form

```lisp
(defclassifier state (window)
  "The state of the agent in WINDOW, in zmux's words."
  (let ((value (window-attribute window "zmux/state")))
    (values (if (consp value) (first value) value)
            (and value "zmux/state"))))
```

An attribute's value may be a list of strings and a classifier's may not, so
the body chooses one (§ Queries and the facade).

`(defclassifier name (window) docstring body...)` does two things, as
`defcommand` does:

1. It defines the function `name` of one argument, so config can call and
   test it.
2. It registers an entry under the string `(string-downcase (symbol-name
   'name))`, here `"state"`. That string is the classifier's name
   everywhere outside Lisp: the key in a window's classifications, in a
   query's maps and in a style entry.

The body returns the value, and as a second value the source. The value is
one attribute string or NIL for unclassified (DEC-495). The source is an
attribute string or NIL; it says what decided, such as the attribute key
read. A body that returns one value has a NIL source.

The lambda list is exactly one required parameter. A docstring is required:
the listing is the kind's documentation. Both are checked at macroexpansion
and a breach is a definition error.

The name must be a legal attribute key (`attribute-key-p`: 1 to 64
characters of `A-Za-z0-9._-/`), because it is a key of an attribute record
(DEC-495). A symbol whose lowercased name is not one is refused at
macroexpansion. `attribute-key-p` and `attribute-string-p` are internal to
`orrery.model` today; the model exports both for the WM layer.

Evaluating the form again replaces the entry with a fresh one: enabled, with
its timings at zero (DEC-493, DEC-494). Two symbols with the same name in
different packages are one entry, the later definition (DEC-500).

### The entry and the registry

A new file, `src/wm/classifiers.lisp`, holds the kind. It loads before
`src/wm/wm.lisp` and knows nothing of the WM object: it takes windows as
opaque values.

```lisp
(defstruct (classifier (:copier nil))
  "A registered classifier. NAME, DOCUMENTATION and FUNCTION are its
definition and never change. The rest is its health, which only the derive
step writes, on the WM thread."
  (name "" :type string :read-only t)
  (documentation "" :type string :read-only t)
  (function nil :type function :read-only t)
  (failure nil)          ; NIL, or the report of the condition that disabled it
  (worst-time 0)         ; the longest pass, in milliseconds
  (overruns 0)           ; every pass over the budget
  (overrun-run 0)        ; the passes over the budget in a row, now
  (overrun-reported-p nil))

(defvar *classifiers* '()
  "The registered classifiers, in the order first defined. The list is never
modified: REGISTER-CLASSIFIER replaces it.")

(defun register-classifier (classifier) ...)   ; the one writer of *CLASSIFIERS*
(defun registered-classifiers () ...)          ; the one reader: the list now
(defun classifier-enabled-p (classifier) ...)  ; (null (classifier-failure c))
```

The reader is not named `classifiers`: the commands layer uses the WM
layer's package, so that symbol is the query's (§ The listing).

`register-classifier` holds a lock of its own, records the variable with
`own-global`, and stores a new list: the old one with the entry of the same
name replaced in its place, or the new entry at the end. A reader takes the
list once and walks it without the lock; it sees the old list or the new,
never a mix. This is the command table's pattern
(`src/session/command-table.lisp`), which the WM layer cannot use because it
may not depend on the session layer.

The entry holds the function object, not the symbol. A failed unit that
contained a `defclassifier` therefore gets the old behaviour back with the
old list, although the symbol's function stays redefined. Config loads
outside any unit, so this matters only for a form evaluated through
`call-in-wm`.

```mermaid
stateDiagram-v2
  [*] --> enabled: defclassifier
  enabled --> enabled: pass completes (timings updated)
  enabled --> disabled: a call signals, or returns a wrong type
  disabled --> enabled: defclassifier again (fresh entry)
  enabled --> enabled: defclassifier again (fresh entry, timings zero)
```

The diagram is the whole lifecycle of one name. There is no timer and no
retry: only a definition leaves `disabled` (DEC-493). An overrun never
leaves `enabled` (DEC-494).

No entry is ever removed. The kind has no `undefclassifier`: a classifier
that should stop is redefined to return NIL. This is the drafter's choice;
no ruling asked for removal, and DEC-223's other kinds have none.

### The listing

The `classifiers` query lists the registry for the shell and the REPL, as
`commands` lists the command table. It is defined in
`src/commands/queries.lisp` and runs on the WM thread, so it reads health
that no pass is writing.

| field | type | value |
|---|---|---|
| `name` | string | the classifier's name |
| `summary` | string | the first line of its documentation |
| `doc` | string | its documentation |
| `enabled` | boolean | false while disabled |
| `failure` | string | the report of the condition that disabled it, else null |
| `worst_ms` | number | its longest pass, in milliseconds |
| `overruns` | integer | its passes over the budget |

The line is `name enabled summary`.

### Provisional

DEC-223 asks each kind for an origin (who registered an entry) and a
stability mark. No kind has either yet; IMP-104 builds them. This kind is
documented as provisional in `docs/configuration.md` and SPEC-005 and gets
both there.

The facade (`orrery`) exports `defclassifier` and `window-attribute`.
`(window-attribute window key)` answers the value under KEY in WINDOW's
attributes, or NIL: the one reader a classifier of attributes needs. The
other readers of ISS-082 stay with ISS-082. The config's `project`
classifier keeps two package-qualified names until then.

<!-- doctrine:section sec-3 -->
## The derive step

The derive step is the one place a classifier is called. It runs once in
each manage sequence, guards and times each classifier, and replaces the
WM's copy of the result.

### Its place in the sequence

`manage` (`src/wm/wm.lisp`) gains one step, `derive-classifications`,
between `write-carried-boxes` and `arrange`:

```
drain the mailbox          commands and queries run here, each as a unit
reap, adopt, reconcile...  windows arrive and leave; presses act
write-carried-boxes
derive-classifications     NEW: every classifier, every window
arrange                    plans are made from the new derivation
settle-drags, propose-drops, send-focus
```

It comes after everything in the sequence that can change a fact a
classifier reads: a message's attribute write, an adoption, a press. It
comes before `arrange`, so the plans of this sequence carry this sequence's
classifications. A window adopted in this sequence is classified in it.

`defclassifier` starts no manage sequence. A classifier defined at the REPL is
first called in the next one, which any window event, command or query starts.

The step is skipped with the others in the two stop phases, where `manage`
runs no ordinary step.

### What it computes

`src/wm/classifiers.lisp` holds a function that knows nothing of the WM
object, and `wm.lisp` a step of two lines that calls it:

```lisp
(defstruct (derivation (:copier nil))
  "What one derive step found. VALUES and SOURCES are alists of window to an
attribute record of classifier name to string, sorted by name. A window with
no classification is in neither. Immutable."
  (values '() :read-only t)
  (sources '() :read-only t))

(defun classify-windows (windows &key (classifiers (registered-classifiers))
                                      (budget *classifier-budget*)
                                      (clock #'motion-instant))
  "The DERIVATION of WINDOWS under CLASSIFIERS. Writes each classifier's
health and nothing else." ...)

(defun derive-classifications (wm)                       ; in wm.lisp
  (setf (wm-derived-classifications wm)
        (classify-windows (attachable-windows wm))))
```

The windows are `attachable-windows`: adopted and open, the set the
`windows` query serves.

`classify-windows` loops with the classifiers outermost (DEC-494):

```
for each classifier, in registry order:
  skip it if it is disabled
  start <- clock
  pass  <- contained: for each window, call the function,
                      check the two values, keep (window value source)
  if the pass completed:
      note its time against the budget
      add its rows to the result
  else:
      mark the classifier disabled; its rows are dropped
```

A source without a value is dropped: an unclassified window has no source.

Each value and source is copied as it is kept (`copy-seq`). A classifier
may return the same string object in every sequence, one a config variable
holds, and config may later modify it; a derivation must not change after
it is made, since a plan and a query's answer were made from it.

**A record's shape and bounds.** A window's values, and its sources, are
each a sorted alist of classifier name to one attribute string. That is the
shape of an attribute record, and a query encodes it with the existing
`:attributes` field type, which encodes and checks no bound. It is not a
window's attribute record: the aggregate bounds of a write (32 keys, 8192
bytes; `within-record-bounds-p`) guard what clients store, and do not apply
to what classifiers derive. Each key and each value is bounded singly (64
and 256 characters), so a window's record is bounded by the number of
registered classifiers. Nothing calls `attribute-record-p` on it. With 33
classifiers that all answer for one window, the window has 33
classifications and the query serves 33 keys. This reads DEC-495's "an
attribute record" as the shape and the encoding; it is the drafter's
reading.

### The guard

Each classifier's pass is one `call-contained` step, named `"classifier
NAME"`. DEC-447 allows containment per item where a loop exists and the
slice names it; this is that loop, and the item is one classifier's pass.

A pass fails when a call signals a serious condition, or returns a value
that is not NIL or an attribute string, or a source that is not NIL or an
attribute string (DEC-495). The check signals an error inside the contained
step, so a wrong type takes the same path as any other failure. Then:

- `call-contained` reports the failure once to the sink, as for any
  contained step.
- The entry's `failure` is set to the condition's text, which disables it
  until it is redefined (DEC-493). The text is made by `condition-report`
  (`src/model/contain.lisp`), which bounds it and never signals: a
  condition whose own report signals is named by its type. `:on-failure`
  runs after the unwind and outside the guard, so nothing in it may signal;
  it does this one thing.
- **The whole pass is discarded.** If the classifier answered for window A
  and failed on window B, A gets no classification from it in this
  sequence: not in the WM's copy, so not in a query, and not on the plan, so
  not in chrome. This is the drafter's reading of DEC-493's "while disabled
  it classifies no window": the classifier is disabled from the sequence in
  which it failed, not from the next.
- Every other classifier's pass stands. Passes share no state: each builds
  its own rows, and the result is assembled after.

**The debugger.** `(break)`, and `error` of a condition that is not serious,
pass `call-contained`'s handler and would reach the debugger, where the session
skips the whole event and the classifier stays enabled. So the pass binds
`sb-ext:*invoke-debugger-hook*` to `fail-at-debugger`, which signals an error
for the condition: entering the debugger fails the pass and disables the
classifier like any other failure.

"Serious condition" is wider than DEC-493's "signals an error": it includes
stack exhaustion and an interrupt that lands in the classifier.
`call-contained` is the one handler DEC-444 provides, and a narrower one
would let a stack overflow in config end the manage sequence. The cost is
that a stray interrupt disables a healthy classifier until it is redefined.
This is the drafter's choice.

A fault in the step outside any classifier is not contained. It ends the
sequence as any other step's does (DEC-447), and the WM keeps the previous
derivation.

### The budget

`*classifier-budget*` is a new config variable in `orrery.wm`, exported by
the facade: the milliseconds one classifier's pass over all windows may
take. Its shipped default is 1 (DEC-494). NIL, or anything else that is not a
real number, is no limit.

After a pass that completes, with `elapsed` its time on the monotonic clock:

```
worst-time <- max(worst-time, elapsed)
if elapsed > budget:
    overruns    <- overruns + 1
    overrun-run <- overrun-run + 1
    if overrun-run >= 3 and not overrun-reported-p:
        report once; overrun-reported-p <- true
else:
    overrun-run <- 0
```

The report goes to the same sink: `(report-contained :contained "classifier
NAME" condition nil)`, the condition of a new type `classifier-overrun`
whose text names the time and the budget, with no frames. A sink that fails
is silent there. Nothing is signalled and nothing is disabled. A redefinition makes a fresh entry, so it can report once again.

The time includes whatever happens inside the pass, a garbage-collection
pause too; "three running" is the guard against that (DEC-494). The clock
is a parameter so that a test can inject one.

Not measured, and so assumed: a classifier costs microseconds per window;
SBCL's pauses are of the order of milliseconds. The listing's `worst_ms`
is the measurement; § Code impact and verification has the first figures.

### Where the result lives

The WM object gains one slot, `derived-classifications`, holding the latest
`derivation`. The derive step is its only writer and replaces it whole
(DEC-498). Its readers are `plan-inputs`, which takes the values, and the
window queries and the state snapshot, which take both (§ Queries and the
facade).

`plan-inputs` is "the only place they are chosen" for a plan's inputs, so
every plan, stored or not, gets the latest derivation there: the plans
`arrange` stores, and the unstored ones `fresh-plan` and `display-plan`
make for a command, a drag or a query between derive steps.

Nothing is persisted. The slot is not in restart state (DEC-193), and after
a restart the first manage sequence derives again from the restored
attributes.

### Rollback

A failed unit puts back what the WM owns (DEC-443, DEC-445). The new state
stands as follows. This is the drafter's classification under DEC-445.

| state | written by | under rollback |
|---|---|---|
| `wm-derived-classifications` | the derive step only | excluded, reason `:e3`: a projection a later step derives again |
| a classifier's health slots | the derive step only | not in the image; never written inside a unit |
| `*classifiers*` | `register-classifier` | recorded by `own-global`, so a failed unit that registered restores the old list |

The derive step is a manage step. It runs outside every unit: units are
messages, presses and callbacks (DEC-441), and `manage` opens none around
its own steps. So no unit can leave a half-written derivation or health
behind, and a rollback has nothing of them to undo.

The consequence to accept: after a unit fails and its attribute write is
rolled back, the slot is untouched and still correct, because the derive
step had not yet seen the write.

A classifier that breaks its contract and writes WM state does so outside a
unit. Nothing rolls it back. The contract is DEC-491's and is documented,
not enforced.

### When a query sees an attribute write

Commands and queries both run as mailbox messages, in the drain at the start
of a manage sequence, before the derive step. A drain runs the messages
queued when it starts; one posted later waits for the next sequence
(`src/model/mailbox.lisp`). From that, and DEC-498's "the query reads the
WM's copy":

```mermaid
sequenceDiagram
  participant C as client
  participant M as manage sequence N
  participant M2 as manage sequence N+1
  C->>M: set-window-attributes (W)
  Note over M: drain: W runs, commits
  M-->>C: reply to W
  Note over M: derive step: sees W
  Note over M: arrange: chrome shows W
  C->>M2: windows (Q)
  Note over M2: drain: Q reads the derivation of N
  M2-->>C: reply: classifications include W
```

The diagram is the ordinary case: a client that waits for the reply to its
write before it asks.

1. **A query sent after the write's reply sees the write.** The query is
   posted after sequence N's drain began, so it runs in a later sequence,
   after N's derive step.
2. **A query queued in the same drain as the write, behind it, does not.**
   It runs before the derive step and reads the previous derivation. Its
   `attributes` show the write; its `classifications` are one sequence old.
   Two clients can produce this, or one that sends both without waiting.
3. **Code in the same unit as the write does not.** A command that writes
   an attribute and then needs the classification calls the classifier's
   function, which `defclassifier` defined for that purpose.
4. **The exception to 1.** If a step of sequence N between the drain and
   the derive step fails, N ends there (DEC-447) with the old derivation,
   and N's chrome is not redrawn either. A query in N+1 then still reads
   the old derivation; N+1's derive step corrects it.

So the query reports what is painted, or what was last painted, never a
classification that chrome has not been given. That is DEC-498's reason for
reading the WM's copy. The one-sequence lag of case 2 is its cost and is
documented with the query. This ordering is the drafter's statement of what
DEC-498 and the mailbox imply; it is no new ruling.

### Cost

Every manage sequence runs classifiers times windows calls and two clock
reads per classifier, a query's sequence included, since a query is a
mailbox message. With no classifier registered the step is one read of an
empty list.

<!-- doctrine:section sec-4 -->
## The style's `:classified`

The style gains one setting, `:classified`: an ordered list of entries, each
a classification and the colour changes a matching subject takes. Its
reader is `style-classified`; the facade exports it (DEC-293). The shipped
default is the empty list.

### An example

```lisp
(set-style
 :classified
 '(((project "orrery") :inner-border (:focused "#458588"))
   ((state "working")  :bar-inactive ("#3c3836" "#b8bb26"))
   ((state "blocked")  :rises t
                       :bar-inactive  ("#cc241d" "#fbf1c7")
                       :tab-inactive  ("#cc241d" "#fbf1c7")
                       :bar-minimised ("#7c1d1a" "#fbf1c7"))))
```

A window whose `state` is `"blocked"` gets a red inactive title bar, a red
inactive tab and a dark red bar when minimised. Because the entry rises, a
container that holds such a window gets the same three pairs on its own bar
or tab. `"working"` colours only the window itself. A window that matches
several entries takes all of them, in list order, the later winning where
two change one setting (DEC-491).

### The grammar

```
classified := ( entry* )
entry      := ( (name value) change* )
name       := a symbol or a string; stored as its lowercased name
value      := an attribute string, matched with STRING= (DEC-495)
change     := :rises boolean
            | pair-key   (fill text)
            | border-key (:focused colour :unfocused colour)
            | :rings     ( ring-colours* )
            | :float-shadow colour
pair-key   := :bar-focused | :bar-active | :bar-inactive | :bar-minimised
            | :tab-focused | :tab-active | :tab-inactive
border-key := :inner-border | :outer-border
ring-colours := (:focused colour :unfocused colour) | NIL
```

A colour is a colour designator, as everywhere in the style. In a border's
or a ring's plist either key may be left out; the one left out keeps the
style's colour.

These are DEC-491's "colours of the window's own chrome" and no more.
`:bar-border`, `:embed-border`, the selection and split colours and the pad
dim are not a window's own and are refused. So is every size.

### Colours without sizes

DEC-491 lets an entry change colours only. A pair holds nothing but colours,
so an entry gives a pair as the style does. A border, a ring and the float
shadow each hold a size beside the colour, so an entry gives their colours
alone and the size is inherited when the subject's style is resolved
(DEC-498), against the style of the context the plan is for:

| change | inherits | where the style has none |
|---|---|---|
| `:inner-border`, `:outer-border` | the border's width and whether it is reserved | no effect: there is no border to colour |
| `:rings`, by position, innermost first | each ring's width and whether it is reserved | colours beyond the style's last ring have no effect; NIL leaves a ring as it is |
| `:float-shadow` | the shadow's offsets | no effect |

"No effect" and not an error, because the number of rings and the presence
of a border can differ between contexts (`:pinned` may change them), and
the list is one for all contexts (DEC-499).

The shapes in this subsection are the drafter's. DEC-491 and DEC-498 rule
that the width is inherited; no ruling gave the written form, nor the rule
for rings.

### The check

`make-style` checks `:classified` as it checks every setting, so
`set-style`, `style-with` and an init file all refuse a bad list before
anything changes. `checked-classified` answers a fresh, normalised copy:
names as lowercased strings, colours as integers. It is idempotent, since
`style-with` passes every stored setting through `make-style` again.

It signals an error naming `:classified` and the entry when:

- the list or an entry is not a proper list, or an entry's head is not a
  list of a name and a value;
- the name, lowercased, is not a legal attribute key, or the value is not
  an attribute string;
- the changes are not a plist, or a key is not one the grammar names. This
  refuses `:pinned` and `:classified` inside an entry (DEC-499), and every
  size;
- a key occurs twice in one entry's changes, or in one border's or ring's
  plist. A plist would silently keep the first; two entries for one
  classification are a different thing and are allowed (below);
- a value does not fit its key: a pair that is not two colours, a border
  plist with a key other than `:focused` and `:unfocused`, a `:rises` that
  is not T or NIL.

A pair may not be NIL: an entry changes a colour, it does not take one
away.

`checked-pinned` gains `:classified` among the keys it refuses, so there is
one list for all contexts (DEC-499).

Not checked, on purpose:

- **Whether a classifier of that name is registered.** The style is the
  model's and the registry the WM layer's, and an init file may set the
  style first. An entry for an unknown or a disabled classifier matches no
  window.
- **Duplicates.** Two entries for one classification are both laid, in
  order.

### `:rises`

`:rises` is the opt-in of DEC-492, on the entry. An entry without it applies
to a matching window only. An entry with it also applies to every container
that holds a matching window, at any depth, and there only its bar and tab
pairs count; its border, ring and shadow changes stay with the window.

The name is the drafter's. DEC-492 left it to this design. "Rise" is the
decision's own verb, and neither `src/packages.lisp` nor the glossary
(PRD-002) uses the word for anything else.

### The order of changes

A subject's colours come from four layers, the later over the earlier
(DEC-499):

```
the global style                 *style*
:pinned changes                  in the pinned context only
the context's own changes        gaps and title bars only
matching :classified entries     in list order
```

The first three make the plan's one style, as today (`context-style`,
unchanged). The fourth is laid per subject when the plan is made (§ On the
plan). Two things follow:

- A context's theme cannot hide a classification: `:pinned` may recolour
  every bar, and a blocked window in the pinned context is still red.
- The minimised fallback of DEC-346 reads the result. A style with no
  `:bar-minimised` draws a minimised bar in its inactive pair, so an entry
  that sets only `:bar-inactive` also colours that window's minimised bar.
  An entry that sets `:bar-minimised` wins there, in any style.

<!-- doctrine:section sec-5 -->
## On the plan

The plan carries each window's classifications and, for each subject that
an entry changes, the style its chrome is drawn with. Both are made when the
plan is made (DEC-498). Chrome asks the plan for a subject's style in the
four places it reads a subject's colour.

### The slots

`plan-inputs` and `plan` each gain a slot `classifications`: the values
alist of the latest derivation, `((window . record) ...)`, the same object
for every cell's plan and not filtered to the cell's windows. `plan` gains a
second slot, `subject-styles`. Each is named in `plan-inputs-with` and
`plan-with` as their docstrings require.

```lisp
;; plan-inputs, plan
(classifications '() :read-only t)   ; ((window . (("state" . "blocked") ...)) ...)
;; plan only
(subject-styles '() :read-only t)    ; ((subject style . changes) ...)
```

`subject-styles` holds one entry per subject that at least one entry
changes: the subject, a window or a container; its resolved style; and the
merged changes that made it, a plist of the settings the entries set. A
subject not in it is drawn with `plan-style`.

One reader serves chrome:

```lisp
(defun subject-style (plan subject)
  "The style SUBJECT's chrome is drawn with in PLAN, and as a second value
the plist of the settings its matching :CLASSIFIED entries set. PLAN's own
style and NIL for a subject no entry changes."
  ...)
```

### What stays as it was

- **`plan-style`** is still the plan's one style, the context's, and is
  what `plan-current-p` and the drag code compare with EQ.
- **`plan-current-p`** compares neither new slot, and its docstring says
  why: they change colours only (DEC-037), so they are no geometry input
  (DEC-133).

  That raises one question: can a plan judged current be reused with stale
  colours? No. `plan-current-p` has one caller, `cell-plan-current-p`
  (`src/wm/drag.lisp:84`), used twice, both by the drag code: to decide
  whether the pointer may trust a stored plan's geometry, and whether a
  release may store its drop. Neither keeps a plan in place of a new one.
  `arrange` replans every shown cell in every manage sequence without
  asking (`replan`), so a stored plan's colours are at most as old as the
  last derive step. And a drag's identity is not disturbed: a classification
  that changes mid-drag leaves `plan-style` EQ and every compared input
  equal, so the drag goes on.
- **Plans derived from a plan** keep both slots, because each is made by
  `plan-with`: a tier's layer plan, a float's picture, a plan less its
  closed windows, a zoomed plan, a frame plan (DEC-329). A test fixes this
  for each.
- **A rule plan** from `evaluate`, and the empty plan, have neither.

### Resolving a subject's style

`shown-plan` is the one function every shown plan comes from. Its last step
becomes `classified-plan`, a pure function of the finished plan:

```
classified-plan(plan, classifications):
  entries <- (style-classified (plan-style plan))
  if entries or classifications is empty: plan with no subject styles
  for each window W the plan places that has a record:
      W's entries      <- the entries whose (name value) is in W's record
      if any: W takes them all
      rising           <- those of them with :rises
      if any: each container in W's lineage, in the tree of the plan that
              holds W, takes them
  for each subject that took entries:
      order its entries by their position in the style's list, each once
      changes <- their colour changes merged in that order, the later
                 winning leaf by leaf (below); for a container, bar and
                 tab pairs only
      style   <- plan-style with the changes, sizes inherited (below)
      keep (subject style . changes) unless the changes are empty
```

Three points:

- **List order, not window order.** A container that holds a `"working"`
  and a `"blocked"` window takes both rising entries in the order the style
  lists them. Which window comes first in the tree does not matter. This is
  DEC-492's union.
- **Any depth, and embeds.** A window's lineage is every container between
  it and the root of the tree that holds it, a float's own tree included. A
  plan is made from the shown tree, in which an embed stands as a container
  (`embedded`) over its home's windows, so an embed's bar takes its
  windows' rising classifications by the same walk.
- **Only what the plan places.** A window in `classifications` that this
  cell does not hold is passed over.

**Merging, leaf by leaf.** The unit an entry sets, and a later entry
overrides, is one colour slot, called a leaf here:

- a pair key, whole: `(fill text)` is one leaf, since an entry must give
  both;
- `:focused` and `:unfocused` of a border, each its own leaf;
- `:focused` and `:unfocused` of the ring at each position, each its own
  leaf; a NIL at a position sets no leaf;
- the shadow's colour.

So if entry A sets `:inner-border (:focused red)` and a later entry B sets
`:inner-border (:unfocused blue)`, a window that matches both has a border
red when focused and blue when not. Merging by top-level key would lose
A's red. The merge is done first, over the entries' own colours; sizes are
inherited once, after it.

An entry is identified by its position in the style's list, not by its
classification. Two entries for `(state "blocked")` with another between
them are three entries, laid in that order; a subject reached by the same
entry through two windows takes it once.

**Inheriting sizes.** The changes of an entry hold colours only (§ The
style's `:classified`). To lay them, each is turned into the setting
`style-with` takes, against `plan-style`:

| change | becomes |
|---|---|
| a pair | itself |
| `:inner-border`, `:outer-border` | the style's border with the leaves given replaced; dropped when the style has none |
| `:rings` | the style's rings, each with the leaves given at its position replaced |
| `:float-shadow` | the style's offsets with the colour given; dropped when the style has no shadow |

The stored `changes` are these, after inheritance. The style is then one
`style-with` per subject per plan.

**The invariant.** A subject's style differs from `plan-style` only in
colours: every size, gap, font and width is equal. Two things rest on it.
Layout is not disturbed, since chrome's geometry is computed from
`plan-style` as before. And one resolution serves every picture of the
plan: a float's picture has `floating-style` of the plan's style, which
differs in gaps alone, and the readers handed a subject's style read no
gap. A test asserts the invariant over every setting an entry cannot name.

**Cost.** With no entry or no classification, nothing is walked. Otherwise
one `assoc` per placed window, one lineage walk per window with a rising
match, and one `style-with` per changed subject, in each plan of each
manage sequence. `render` between sequences reads the stored result. That
`assoc` over tens of windows is cheap is assumed, not measured.

### Where chrome reads it

Chrome's colour readers are unchanged in what they compute. Four callers
pass the subject's style where they pass `plan-style` today:

| caller (`src/model/chrome.lisp`) | subject | reader handed its style |
|---|---|---|
| `child-bar-steps` | the bar's subject, a window or a container | `state-colours`, `frame-colours` |
| `bar-tab-steps` | each tab's item, a window or a container | `tab-colours` |
| `ring-strips` | each framed window | `window-ring-strips` |
| `shadow-strips` | each window | `window-shadow-strips` |

Everything else keeps `plan-style`: a tab bar's separators and a bar's own
border (`:bar-border`), container borders and frames, a floating
container's shadow, the selection and split marks. Those are not a
subject's own colours (DEC-491), or are a container's border, which takes
no classification (DEC-492).

In `ring-strips` and `shadow-strips` only the style handed to the strip
function changes; the boxes and cuts beside it are still computed from
`plan-style`. By the invariant the two agree on every width.

### An embed's frame

An embed's bar and tab already take their colours from the embed's frame
(`frame-colours`) in place of the style's pair. DEC-492 orders the three:
a classified pair, else the frame, else the style. Because a subject's
style alone cannot say whether a pair came from an entry, the readers of an
embed's colours use the second value of `subject-style`, the changes:

```
bar of subject S in state st (child-bar-steps):
  key <- the pair key of st: :bar-focused, :bar-active, :bar-inactive, :bar-minimised
  if S's changes set key:        that pair
  else if frame-colours(S, st):  the frame's pair        (embeds only; never minimised)
  else:                          state-colours(st, S's style)
```

`state-colours` keeps DEC-346's fallback, on S's style: a minimised bar
with no minimised pair takes the inactive pair, classified or not.

A tab (`tab-colours`) follows the same order. Its key by state:

| the tab's child is | key | then |
|---|---|---|
| minimised | `:bar-minimised` | no frame, as today; else the subject's style's minimised pair, else its `:tab-inactive` (DEC-346) |
| not the active child | `:tab-inactive` | today's rule: the style's fill with the frame's colour as text for an embed |
| active, container focused | `:tab-focused` | the frame, else the style |
| active otherwise | `:tab-active` | the frame, else the style |

A minimised tab reads a bar key, not a tab key: one minimised pair serves
bars and tabs alike (`make-style`). So an entry that sets `:tab-inactive`
and no `:bar-minimised` colours a minimised tab only where the style has no
minimised pair.

For a subject that is not an embed, `frame-colours` is NIL and the order
reduces to the subject's style.

The frame ring itself takes no classification.

### A worked case: one blocked window behind a folded container

A tabbed container C holds windows A and B. Both are `(state "blocked")`,
and C is folded to a strip, so neither window's bar is drawn. The style has
the rising entry of § The style's `:classified`.

| step | derivation | `subject-styles` | C's strip |
|---|---|---|---|
| start | A, B blocked | A, B, C | red: C's inactive pair is the entry's |
| A's attribute cleared | B blocked | B, C | red: B still rises to C. The picture is equal, so chrome sends nothing for it |
| B's attribute cleared | none | none | the style's inactive pair: one `:draw` |

At each step the plan's geometry inputs are unchanged, so every size
proposed is the one proposed before. C's strip shows the label of its
caption window whichever window coloured it (DEC-492 accepts that a tab
can take a colour while its label names another window).

<!-- doctrine:section sec-6 -->
## Queries and the facade

A classification is read outside Lisp through the window queries, and the
kind through the `classifiers` query (§ The classifier kind). Both read
what the derive step last made; neither calls a classifier (DEC-498).

### A window's two maps

`window-item` (`src/commands/queries.lisp`), the one shape every window
query serves, gains two fields:

| field | type | value |
|---|---|---|
| `classifications` | `:attributes` | classifier name to value, `{}` when the window has none |
| `classification_sources` | `:attributes` | classifier name to source, `{}` when none; a classification with a NIL source has no key here |

So `windows` and `orphans` serve them, and any later query built with
`define-window-query`. The `:line` of those queries is unchanged. A field
per classifier is not possible: a query's fields are fixed when it is
defined.

The item reads the WM's copy through one WM-layer reader,
`(window-classifications wm window)`, which answers the window's values
record and its sources record, each NIL for a window the latest derivation
did not classify: a window with no classification, or one adopted since the
derive step.

```json
{"id": "w12", "title": "zmux: orrery", "app_id": "ghostty",
 "attributes": {"zmux/state": "blocked", "zmux/project": "orrery"},
 "classifications": {"project": "orrery", "state": "blocked"},
 "classification_sources": {"project": "zmux/project", "state": "zmux/state"}}
```

(Other fields left out.) The maps are sorted by name. They may hold more
keys than a window's attribute record may (§ The derive step).

### The shell filter

The config's hand-written `classified-windows` query goes. The windows
whose `state` is `"blocked"`:

```sh
orrery --json windows | jq 'map(select(.classifications.state == "blocked"))'
```

The prototype's two-key filter:

```sh
orrery --json windows \
  | jq 'map(select(.classifications.project == "orrery"
                   and .classifications.state == "blocked"))'
```

A classifier whose name holds `/`, `.` or `-` is read as
`.classifications["a/b"]`.

When the answer is current is stated in § The derive step, with its four
cases. In short: a query sent after an attribute write's reply sees the
write, unless the write's manage sequence ended before its derive step; a
query queued behind the write in the same drain is one manage sequence
behind. The `windows` query's documentation says so.

### In the event feed

SPEC-001 § Event stream rules that an event's window carries the `windows`
query's fields, and a test holds the feed to it
(`the-window-fields-are-the-windows-querys`, `t/events.lisp`, whose one
exception is `focused`). The parity is kept, and a change of classification
is reported. Decided by the user, 2026-12-26, over carrying the maps with
no event of their own and over an exception to SPEC-001.

- **The snapshot carries both maps.** `live-window-facts`
  (`src/model/restart-state.lisp`) gains `classifications` and
  `classification-sources`, beside the title, pid and size: facts only a
  running WM has. `state-windows` fills them from the WM's copy
  (`window-classifications`). They are not in `window-facts`, the saved
  part, so nothing is persisted and the saver, which compares saved state
  alone (`same-saved-state-p`), does not write for them.
- **The feed's window item gains both fields**, after `attributes`, in
  `*event-table*` and `window-fact` (`src/model/events.lisp`). Every event
  that carries a window carries them.
- **A change is a `window_changed`.** That event today reports a window
  whose app id or attributes differ between two snapshots. It now also
  reports one whose classifications or sources differ: the two readers
  join the app id and the attributes in the `windows-differing` call of
  `change-events`. No event name is added. Separately,
  `window-entry-live-equal-p` compares the two maps too, so a change of
  classification alone makes the snapshots unequal and is published. Both
  are needed: unequal snapshots alone publish, but emit no event.

The snapshot is a third reader of the WM's copy, beside the plan inputs and
the queries. DEC-498 names those two; the snapshot reads the same values at
the same point and calls no classifier.

**When the feed is current.** `publish-state` runs in `manage`'s cleanup. In
a sequence that completes, that is after the derive step, so the event that
reports an attribute write carries the classifications derived from it, in
one `window_changed`. The cleanup also runs when a step failed and the
sequence ended before its derive step. Then the event carries the new
attributes with the old classifications, and the new ones follow in a
second `window_changed` at the next successful publication whose maps
differ. That is no guarantee of an event: nothing is published while a
restore is unsettled, a publication that fails is contained and lost
(`publish-state`), and the maps may come out equal.

**Cost.** Each classification change publishes state: one snapshot
comparison that fails and one call of each subscriber, where before only
the attribute write did. A classifier whose answer changes in every
sequence would publish in every sequence; the contract (a function of WM
state) makes that a classifier of something that changes every sequence.

### The facade

The facade (`orrery`) gains four names:

| name | what |
|---|---|
| `defclassifier` | the defining form |
| `window-attribute` | `(window-attribute window key)`: the value under KEY in WINDOW's attributes, or NIL |
| `style-classified` | the reader of the new setting (DEC-293) |
| `*classifier-budget*` | the budget, in milliseconds |

`window-attribute` is defined beside `window-attributes` in
`src/wm/wm.lisp`. An attribute's value is a string or a list of strings; a
classifier's value must be one string (DEC-495). A classifier that returns
a list-valued attribute as it is breaks its contract and is disabled, so a
classifier of an attribute that can be a list chooses one string from it.
`docs/configuration.md` says this beside the form.

`classifiers`, a query, is in the facade as every name the commands layer
exports is. The facade has no reader of a window's classifications from
Lisp: code on the WM thread that needs one calls the classifier's function
(§ The derive step, case 3).

<!-- doctrine:section sec-7 -->
## Config

The prototype in `~/.config/orrery` moves to the new form. It is done after
the build with this slice is promoted, not before: the config must match
the deployed build.

### `classify.lisp`

| now | after |
|---|---|
| `agent-state`, a function | `(defclassifier state (window) ...)` |
| `project-of`, a function | `(defclassifier project (window) ...)` |
| `attribute`, a helper over `orrery.wm:window-attributes` | the facade's `window-attribute` |
| `classified`, the helper that reads keys in order of trust | kept; it answers a value only when it is one string |
| `blocked-p`, `restore-blocked` | kept; `blocked-p` calls `(state window)`, the function the form defines |
| the `classified-windows` query | removed (§ Queries and the facade) |
| `*blocked-colour*`, `mark-colours`, the `sb-int:encapsulate` of `orrery.model::frame-colours` | removed; replaced by the style below |

```lisp
(defclassifier state (window)
  "The state of the agent in WINDOW in zmux's words (blocked, working, done,
failed), and what decided it."
  (classified window '("zmux/state")))

(defclassifier project (window)
  "The name of WINDOW's project, and what decided it."
  (classified window '("user/project" "zmux/project")
              #'context-project "its context"))
```

`project` still reaches two names outside the facade,
`orrery.commands::context-project-id` and `orrery.wm:window-contexts`,
until ISS-082. `restore-blocked` still reaches
`orrery.commands::restorable-occurrences`. Neither is the model, and
neither runs in drawing.

The file's last form today removes and re-adds the wrap. After the change
it must still remove it once, for a session that loaded the old file:

```lisp
(sb-int:unencapsulate 'orrery.model::frame-colours 'window-marks)
```

That line goes in a later edit, once no running session has the wrap.

### `init.lisp`

The user's two wishes are one entry, with the red inactive bar the
prototype drew:

```lisp
(set-style
 :classified
 '(((state "blocked") :rises t
                      :bar-inactive  ("#cc241d" "#fbf1c7")
                      :tab-inactive  ("#cc241d" "#fbf1c7")
                      :bar-minimised ("#7c1d1a" "#fbf1c7"))))
```

`:tab-inactive` is the solid red inactive tab; `:bar-minimised` the dark
red minimised bar. `:rises` is on, so a container that hides a blocked
agent shows it; the user may turn it off. The colours are placeholders for
the user to set.

The prototype coloured only the fill and chose a legible text colour itself
(`legible-on`). A pair in the style names both colours, so the entry states
the text colour.

### What does not change

zmux and the `zmux/state` attribute are untouched: the fact still arrives as an
attribute write, and the classifier reads it. `integrations.lisp` changes one
call: it used `classify.lisp`'s `attribute` helper, and now calls
`window-attribute`.

<!-- doctrine:section sec-8 -->
## Code impact and verification

### Code

| path | change |
|---|---|
| `src/wm/classifiers.lisp` (new, before `wm.lisp` in `orrery.asd`) | the `classifier` entry, `*classifiers*`, `register-classifier`, `registered-classifiers`, `defclassifier`, `derivation`, `classify-windows`, `*classifier-budget*`, the `classifier-overrun` condition |
| `src/wm/wm.lisp` | the WM slot `derived-classifications`, excluded `:e3` in `define-owned-slots`; `derive-classifications` and its call in `manage`; `window-classifications`; `window-attribute`; `plan-inputs` hands the values to the plan inputs |
| `src/model/style.lisp` | the `classified` slot; `checked-classified`; `make-style` and `style-with` name it; `checked-pinned` refuses it; the function that turns merged changes into `style-with` settings against a style |
| `src/model/plan.lisp` | `classifications` on `plan-inputs` and `plan`, `subject-styles` on `plan`, both in the two `-with` functions; `classified-plan` as the last step of `shown-plan`; `subject-style`; `plan-current-p`'s docstring |
| `src/model/chrome.lisp` | `child-bar-steps`, `bar-tab-steps`, `ring-strips`, `shadow-strips` pass the subject's style; `tab-colours` and `child-bar-steps` apply the order classified pair, frame, style |
| `src/model/attributes.lisp`, `src/packages.lisp` | the model exports `attribute-key-p` and `attribute-string-p`; `orrery.wm` exports the kind's names; the facade gains `defclassifier`, `window-attribute`, `style-classified`, `*classifier-budget*` |
| `src/model/contain.lisp` | `condition-report`'s text is made safe to print and to send: `surrogate-p` and `bounded-line` |
| `src/model/restart-state.lisp`, `src/model/events.lisp`, `src/wm/restore.lisp` | `live-window-facts` gains the two maps and `window-entry-live-equal-p` compares them; `*event-table*`'s window item and `window-fact` gain the two fields; `window_changed` also reports a window whose maps differ; `state-windows` fills them |
| `src/commands/queries.lisp` | `window-item` and `define-window-query` gain the two map fields; the `classifiers` query |
| `scripts/perturb-defaults.lisp` | a row for `*classifier-budget*`; the perturbed style gains a non-empty `:classified` (POL-002) |
| `docs/configuration.md`, `docs/control-socket.md` | the kind, marked provisional; the setting and its grammar; the two fields in the query and in events, `window_changed`'s wider cause, the filter and when an answer is current |

`src/session/**` is not touched: the registry is the WM layer's (DEC-500),
so the slice's selector for it is dropped.

Not in this repository, and after promotion: `classify.lisp`, `init.lisp` and
one call in `integrations.lisp`, in `~/.config/orrery` (§ Config).

### Existing tests that change

- `t/layers.lisp`: `*facade-exports*` gains the four names.
- `t/scope.lisp`: the check that every writable slot of the WM is owned or
  excluded must pass with the new slot excluded `:e3`.
- `t/style.lisp`: the tests that name every setting of `make-style` and
  `style-with` gain `:classified`; the `:pinned` test gains its refusal.
- The tests of the `windows` and `orphans` items and of the `commands`
  listing gain the new fields and the new query.
- `t/events.lisp`, `the-window-fields-are-the-windows-querys`: unchanged in
  what it asserts, and it must pass with the two fields on both sides. Its
  world gains a classified window, so the value check covers the maps.
- Tests that build a `live-window-facts` or print an event's window gain
  the two fields.
- `t/zero-style-corpus.sexp` and any test that prints a whole style or
  plan, if the new slots show in what they compare.

No existing chrome test should change: with no classifier and an empty
list, every subject's style is `plan-style`. That they pass untouched is
itself the evidence for "unchanged when unused".

### New tests

No river test (inq-13). The repaint is proved pure; the two styling wishes
and a live state change are shown at closure.

**Style** (`t/style.lisp`, pure)

- `classified-entries-are-checked-and-normalised`: names lowercased,
  colours as integers, the check idempotent through `style-with`.
- `classified-refuses-what-is-not-a-window-colour`: a size, `:bar-border`,
  `:embed-border`, `:pinned`, `:classified`, a NIL pair, a key given twice,
  a name that is no attribute key, each refused with the entry named.
- `pinned-refuses-classified`.
- `classified-changes-merge-leaf-by-leaf`: one entry sets a border's
  focused colour, a later one its unfocused colour; both hold. A later pair
  replaces an earlier pair whole. A NIL ring position leaves the ring.
- `classified-changes-inherit-sizes`: border width and reserve, ring widths
  by position, shadow offsets; no effect where the style has no border, a
  shorter ring list or no shadow.

**Plan** (`t/plan.lisp`, `t/context-style.lisp`, pure)

- `a-classified-window-takes-its-entries-in-list-order`, with two matching
  entries and with three where the first and last name one classification.
- `a-subject-style-differs-from-the-plans-in-colours-only`: the invariant,
  over every setting an entry cannot name.
- `a-rising-entry-colours-every-container-above-its-window`, a float's own
  tree and an embed included; `an-entry-that-does-not-rise-stays-with-its-window`.
- `a-container-takes-the-union-in-list-order`: two windows, two values of
  one classifier, both tree orders, one result.
- `a-container-takes-bar-and-tab-pairs-only`.
- `classified-changes-are-laid-over-pinned-and-a-contexts-own` (DEC-499).
- `derived-plans-keep-the-classification-slots`: layer plan, float picture,
  plan less its closed windows, zoomed plan, frame plan.
- `plan-current-p-ignores-classifications`: equal geometry inputs and a
  changed `classifications` are current.
- `a-window-of-another-cell-is-passed-over`.

**Chrome** (`t/chrome.lisp`, pure)

- `a-classified-bar-tab-border-ring-and-shadow-take-their-colours`, one
  assertion per reader.
- `a-minimised-bar-falls-back-to-the-classified-inactive-pair` (DEC-346),
  and `a-classified-minimised-pair-wins`; the same two for a minimised tab.
- `an-embeds-bar-takes-a-risen-pair-then-its-frame-then-the-style`, per
  state, bar and tab; the inactive embed tab's mixed rule where no entry
  sets the key.
- `a-changed-classification-repaints-and-moves-nothing`: two plans from
  inputs that differ only in `classifications`; `chrome-operations` between
  their chrome is one `:draw` per changed item and nothing else, and
  `arrange-operations` of the two are EQUAL. This is the corrected form of
  the scope's "no geometry operation": proposals are sent in every
  sequence, and the claim is that they do not differ.
- `the-last-match-leaving-a-container-reverts-its-bar`: the worked case of
  § On the plan, three steps; the middle step yields no chrome operation.

**Derive step** (new `t/classifiers.lisp`, on the fixture WM)

- `defclassifier-defines-a-function-and-an-entry`; its definition errors
  (lambda list, missing docstring, illegal name); redefinition replaces in
  place with fresh health; two packages, one name, one entry.
- `a-rolled-back-unit-restores-the-registry`.
- `each-window-is-classified-once-per-sequence`, counting calls.
- `a-failing-classifier-is-disabled-and-its-pass-discarded`: it answers for
  window A and signals on B; A has no classification from it in the WM's
  copy or on the plan in that sequence; a second classifier's values stand;
  one report (`reports-made-by`); it is not called in the next sequence;
  redefining enables it.
- `a-wrong-typed-value-or-source-disables`: a number, T, a list, an empty
  string, a string over 256 characters.
- `a-condition-whose-report-signals-is-still-contained`.
- `a-returned-string-is-copied`: modifying it afterwards leaves the
  derivation as it was.
- `more-classifications-than-a-record-may-hold-are-served`: 33 classifiers
  on one window, values and sources.
- `an-overrun-is-reported-at-the-third-in-a-row-once`, with an injected
  clock: two overruns and a pass within budget report nothing; three in a
  row report once; a fourth does not; worst time and count are kept; a
  redefinition resets all.
- `the-derivation-is-excluded-from-rollback`: a failed unit leaves the slot
  as it was.
- `a-fault-outside-a-classifier-keeps-the-previous-derivation`.
- `an-attribute-write-is-classified-in-its-own-sequence`: after one manage
  sequence carrying the write, the WM's copy and the stored plan both show
  it.

**Commands** (`t/commands.lisp` or beside the window queries)

- `a-window-item-serves-its-classifications-and-sources`, `{}` for none.
- `a-query-in-the-writes-drain-reads-the-previous-derivation`, and
  `a-query-in-the-next-sequence-reads-the-new-one`: the two cases of § The
  derive step, driven through the mailbox.
- `classifiers-lists-each-entry-with-its-health`.
- `window-attribute-answers-a-value-or-nil`.

**Events** (`t/events.lisp`, `t/events-headless.lisp`)

- `window-opened-carries-a-classified-windows-maps`: the wire shape of
  `window_opened` for a classified window agrees with its `windows` item.
- `a-classification-change-alone-is-a-window-changed`: two snapshots that
  differ only in one window's classifications are not `snapshot-equal` and
  give exactly one `window_changed`; the same for a source alone.
- `an-attribute-write-is-one-window-changed-with-its-classification`: one
  completed manage sequence, one event, new attributes and new maps.
- `a-classification-change-saves-nothing`: the two snapshots are
  `same-saved-state-p`.

**Gates.** `just check` with zero warnings on a cold cache (POL-001); the
default-perturbation run green with the two new rows (POL-002).

**Live, at closure, after promotion.** A blocked agent's inactive tab is
solid red and its minimised bar dark red; its state changing repaints the
bar and no window moves; a blocked agent behind a folded container colours
that container's strip and the colour leaves with the last one; `orrery
--json windows` filtered by `jq` lists the blocked windows; `orrery
classifiers` lists `state` and `project` enabled.

### Assumptions carried

The first and third were measured at PHASE-08 and the audit (RV-311 F-8) and
hold; the second is still assumed.

- A classifier costs microseconds per window. Live, 17 windows: the worst pass
  was 0.273 ms (`project`) and 0.168 ms (`state`), so at most 16 µs a window.
- SBCL's garbage-collection pauses are of the order of milliseconds, so
  three overruns in a row are not a pause.
- An `assoc` per placed window over tens of classified windows is cheap. A plan
  of 20 windows took 0.020 ms with none classified, 0.027 ms with 3 and
  0.049 ms with all.

### Decisions and open questions

This design builds DEC-491 as amended and DEC-492 to DEC-495 and DEC-498 to
DEC-500, and changes none of them. It supersedes the scope document on one
point: "no geometry operation" is "equal size proposals" (§ What changes).

The drafter's choices, each marked where it is made, are for the user to
confirm or overrule at review:

1. the key `:rises`;
2. the written form of border, ring and shadow colours in an entry, and
   that a change with nothing to colour has no effect;
3. merging leaf by leaf;
4. `call-contained`, so any serious condition disables, not only an error;
5. a failed pass discarded whole in the sequence it fails in;
6. a window's classification records exempt from the aggregate bounds of an
   attribute record;
7. the rollback classification, `:e3`;
8. no removal form; no facade reader of a window's classifications.

Ruled by the user at drafting, 2026-12-26: the feed keeps SPEC-001's parity
and reports a classification change as `window_changed` (§ Queries and the
facade).

No question is open that blocks the plan.

### Left for reconcile

Done in the revision "reconcile SL-056", which also covers SPEC-004 (the
snapshot's two maps) and REQ-061 (the kinds it names).

- PRD-003 and SPEC-005: six kinds become seven; the kind's forms, its
  registry and listing, marked provisional until IMP-104.
- PRD-002 (glossary): classifier, classification, and "rises".
- SPEC-003: the order of style changes (DEC-499).
- ADR-004 § 6 and SPEC-002: what a plan carries.
- SPEC-001: the manage steps; the two fields of a window item, in the
  query and in an event's window; `window_changed` reporting a changed
  classification; the `classifiers` query.
- The extension-point inventory.

### Follow-ups

- Border colours for a risen classification (DEC-492: the user may return
  to it).
- Layout keyed on a classification; IMP-033's other actions; a filtered
  embed (IDE-043).
- ISS-082: the remaining facade readers, after which the config's
  `project` classifier needs no package-qualified name.

