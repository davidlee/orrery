<!--
Provenance: the deliverable RFC-010 asks for, as a first draft (2026-12-25).
Interpretation, by the agent that compiled rfc-010-research-inventory.md; the
evidence for claims about today's code is there, section numbers cited as
"inv §N". Status: a proposal for the user to challenge. Nothing here is
decided, and no governance record has been changed. Code in this file is
illustrative unless a heading says "proposed contract".
Revised 2026-12-25 after an outside review (charter-review.local.md, not
committed); each point's disposition is in rfc-010-charter-review-disposition.md.
-->

# Things, references and actions: a charter for orrery's interaction model

## 1. Purpose and scope

Orrery has three working integrations outside window management (zmx
terminal sessions, Emacs buffers, Firefox tabs) and a project registry. Each
was built alone. Each has its own listing script, its own action table, its
own rule for finding "the window that shows this thing", and its own check
that the target is still there (inv §3).

This charter states a small shared model so that:

- a new type of thing takes part in the existing pickers, action menus and
  rules with little work;
- a new action is reachable from every interface at once;
- facts about the desktop are stated once and reused by pickers, bars,
  commands and rules.

It covers vocabulary, boundaries and conventions. It does not design a rules
engine, a query language or a picker. It proposes no implementation; section
11 lists experiments.

**Two scopes.** *Orrery the window manager* owns the desktop model, decides
fast and deterministically, holds references to outside things, and exposes
typed commands and queries. *The wider environment* (projects, Panopticon,
Postal, Emacs, agents, the user's own programs) discovers and interprets
things, keeps knowledge and history, and runs long interactions. The first is
one part of the second. This charter governs the window manager and the
vocabulary the two share. It does not give the wider environment a store, an
engine or a home inside orrery (RFC-001: "share a vocabulary, not an
engine").

**The main finding.** Most of the model already exists in orrery under other
names. The command table has typed parameters with a parse step and a resolve
step. The rows protocol is a candidate-source protocol with previews and
action lists. Attributes are a fact store that external programs can write.
Spawn claims tie a window to the thing it shows. The work is to join these
four, not to build a resource layer beside them.

## 2. Design principles

Each is a commitment a later proposal can be tested against.

**P1. Orrery holds references, not resources.** The owner of a thing (Emacs
for a buffer, Firefox for a tab, zmx for a session) holds its state. Orrery
holds a type and an id, and asks the owner when it needs more. Orrery never
keeps a copy of an owner's state that it must keep fresh.

**P2. A type is a parameter type.** Orrery already has one registry of types:
`define-parameter-type`. A type of thing is an entry there. There is no
second registry of "resource types".

**P3. An action is a command seen through one of its parameters.** A command
with a parameter of a type is an action on that type, once for each such
parameter. `move-to-context WINDOW CONTEXT` is an action on a window ("move
it") and on a context ("receive a window"). The list of actions for a type is
read from the command table, not written by hand.

**P4. What the window manager must read at once, it holds.** A fact that a
rule or a query needs synchronously is written into orrery's own state, as an
attribute of a window or context. The wider knowledge that fact came from
stays with its owner or the integration. Attributes are the window manager's
working copy of a small part of what is known, not the place where knowledge
lives. A predicate is a pure function of what orrery holds.

**P5. The representation link is the bridge.** An outside thing matters to a
window manager through the windows that show it. That link, window to thing,
is declared once per type. It makes window operations *available* to the
type. The integration says which of them still mean "act on this thing",
because a window may show much else besides (section 4.2).

**P6. Every implicit target has an explicit form.** "The focused window" and
"the current context" are defaults of parameters, never the only way to name
the target. A frontend captures where the interaction began and passes it
back explicitly.

**P7. Interaction state belongs to the frontend.** Orrery answers stateless
questions: what types exist, what a source lists, what actions apply, what an
action still needs. The picker, Emacs or an agent keeps the session.

**P8. Slow work never runs in the WM thread** (ADR-002). A source or an owner
call runs in a subprocess or a worker thread. Only the window-management part
of an action is a transaction (ADR-006).

**P9. Share a contract only when the meaning is the same.** Two commands
share a verb only if a user could predict one from the other. Uniform names
over different meanings are worse than different names.

**P10. Add an abstraction at the third use.** The config is where the first
two uses live (PRD-003). Each abstraction below names the existing uses that
justify it.

## 3. Vocabulary and conceptual model

### 3.1 Terms

| Term | Meaning | Exists today as |
|---|---|---|
| **thing** | Anything of interest in the working environment. Informal; not a Lisp class. | — |
| **owner** | The program that holds a thing's state and is the authority on it. | orrery, Emacs, Firefox (through Panopticon), zmx, the project registry |
| **type** | A named type of thing. | a parameter type: `window`, `context` |
| **reference** | A type and an id. What orrery holds in place of the thing. | `@4kq7mxa`, a zmx session name, a tab handle |
| **source** | A named listing that yields candidates of one type. | a `defquery`; a rows `source` argv |
| **candidate** | One row of one listing: a reference, plus text and marks chosen for that listing. | a rows-protocol row |
| **action** | A command with a parameter of the type. | `defcommand` |
| **target** | A reference bound to an action's parameter for one call. A role, not an object. | a resolved parameter |
| **place** | Where an effect is shown: a context, a pad, later an output or a position in a tree. | the `context` type; pads |
| **disposition** | How a thing is shown at a place: where it is, brought, alongside, new. | `focus-window`, `attach-window`, move against carry |
| **representation** | A window (or context) that shows a thing. | attribute `zmx`, `emacs-frame`; the Foxmacs title prefix |
| **fact** | Something orrery holds about a window or context. | app-id, title, attributes, membership |
| **predicate** | A named pure function from a window or occurrence and its facts to true, false or unknown. | `blocked-p`, `window-of-app-p` |
| **origin** | Where an interaction began: seat, context, focused occurrence, project, run. | hand-encoded in orrery.el's row key |
| **integration** | The code that knows one owner: its types, sources, representation rule and owner calls. | config files and scripts |

### 3.2 The four the brief asks about

The brief asks for a sharp line between resource, candidate, target and
destination. The line this charter draws:

- A **thing** exists in its owner. Orrery cannot hold it.
- A **reference** is what orrery can hold. It is small and may be stale.
- A **candidate** belongs to a listing. The same reference appears in many
  listings with different text. A candidate has exactly one primary reference
  and may carry others that the listing already knows, such as the window
  that shows a buffer.
- A **target** belongs to a call. It is a reference in the act of being
  resolved. Resolution happens when the action runs, and may refuse.
- A **destination** is a target in one particular role: the place parameter
  of an action that shows something.

One file therefore is one thing, has one reference (its path), appears as
candidates in a project-file listing and a recent-files listing, is the
target of a rename, and is shown at a destination by a visit. Nothing in that
sentence needs the file to be a Lisp object.

"Resource" is dropped as a technical term. It invites a base class, and a
base class invites orrery to hold state it does not own.

### 3.3 Reference lifetimes

A reference is valid within a scope set by its owner. The model must say so,
because three of the four existing integrations break on it (inv §3.5, §5).

| Scope | Examples | Consequence |
|---|---|---|
| durable | project id; path; URL | may be stored in an attribute or a file |
| one orrery run and its restores | window id, context id | safe in a snapshot; check `started` across a restart |
| one owner session | Emacs buffer id; zmx session name | never store; resolve again |
| one connection, a lease | Panopticon tab handle | valid only for the listing that produced it |

Rule: **a stored assertion must not outlive the evidence it rests on, unless
it is checked again before use.** Two ways to keep the rule:

- store the assertion in state that ends when the evidence does. The token in
  `emacs-frame=TOKEN` is minted for one frame and stored on that frame's
  window; both end together.
- check at use. `zmx=NAME` on a window can outlive the session, and zmx may
  reuse the name, so the session is looked up again when it is acted on.

"Durable" describes a name, not the thing behind it. A path names whatever
file is there tomorrow. An action taken later, by a person or an agent, must
allow for that. A lease is resolved when the action runs, and a refusal ("the
tab has gone") is a normal outcome. A live tab and a URL are therefore two types, not one: the tab is a
lease on something open now, the URL is a durable name for something that can
be opened.

This also sorts the brief's "live, dormant and potential":

- **shown** — the thing has a representation;
- **live, not shown** — its owner has it, no window shows it (a detached zmx
  session, a buffer in no frame);
- **potential** — only a durable name exists (a history URL, a project with
  no context).

### 3.4 The model in one picture

```
   owner (Emacs, Firefox, zmx, registry, orrery itself)
     │  holds the thing
     │
     │        integration: the only code that talks to the owner
     ▼
   source ──yields──▶ candidate ──carries──▶ reference = (type, id)
                                                │
                 command table                  │ bound as
   action = command with a parameter ◀──────────┘ target, resolved at call
     │            of that type
     │ shows it at
     ▼
   place + disposition ──acts on──▶ representation (a window) ──▶ occurrence
                                          ▲
                                          │ attribute, written by a spawn claim
                                     the thing's reference
```

### 3.5 Relations

Orrery needs few relations, and none of them needs a graph.

A **relation** here is a named function from a reference of one type to
references of another. It states its evidence:

- **declared** — read from an attribute or the registry;
- **inferred** — computed from a title, a path or a URL;
- **asked** — the owner was called (slow; never in the WM thread).

Two relations carry almost every scenario and deserve to be explicit:

1. **Representation**: window ↔ thing. Stored as an attribute whose key is
   the type's name and whose value is the id. Today: `zmx=NAME`,
   `emacs-frame=TOKEN`. Firefox is the exception: an inferred link from a
   title prefix that a third extension writes.
2. **Project of**: anything → project, with evidence. Today this exists three
   times and disagrees with itself (inv §3.6): a context attribute, a path
   lookup that nothing in `src/` calls, and a window attribute nothing writes.

Other relations (buffer visits file, URL names an issue, issue belongs to a
repository) stay ordinary functions inside the integration that knows them
until a second consumer appears. Chaining them is the "targets at point"
feature of section 4.4, and that is the only place a general mechanism is
needed. It is deferred (section 10).

The brief's four categories map as follows. *Identity*: two references name
one thing (`@4kq7mxa` and `zmx=build` for one window). A buffer and the file
it visits are not this: they are two things with a relation, since the buffer
may hold unsaved text and several buffers may visit one file. *Representation*: a window shows
a thing. *Containment*: orrery's own tree and context membership, already
modelled. *Association*: project of, and everything else.

## 4. Interaction model

### 4.1 Actions come from the command table

*Illustrative.* The zmx prototype today has one command that switches on an
action string, and a query that lists the strings by hand:

```lisp
(defquery zmx-actions ((name string)) …)                     ; hand-written list
(defcommand go-to-zmx-session ((name string) (action string)) …)  ; cond on action
```

Under P2 and P3 it becomes a type and three commands:

```lisp
(define-parameter-type zmx-session :parse #'parse-string-argument)

(defcommand visit-zmx-session ((session zmx-session)) "Go to its window, else attach." …)
(defcommand attach-zmx-session ((session zmx-session)) "Attach in a new terminal." …)
(defcommand kill-zmx-session ((session zmx-session)) "Kill it." …)
```

and one generic query, written once for every type, lists the commands that
have a parameter of that type. A command with two such parameters is listed
once for each:

```
$ orrery --json actions zmx-session
[{"id":"visit-zmx-session","title":"Go to its window, else attach."}, …]
```

The picker's `actions` argv is that query. Its `action` argv is the command
name. The same catalogue already drives orrery.el's generated commands and the
`pick-command` palette, so each new command is at once:

| Entry point | How it reaches the command |
|---|---|
| object first | pick a candidate, Tab, choose from `actions TYPE` |
| verb first | run the command; the frontend completes its parameter from a source of that type |
| implicit target | bind a key; the parameter defaults to the focused thing |
| programmatic | `orrery kill-zmx-session NAME`, or the Lisp function |
| collection first | the frontend maps the command over marked candidates |

These are five routes to one function, which is what the brief asks for.
Verb first needs one new fact per type: which source completes it
(section 4.3).

**Default action.** DEC-434 already says Enter runs the first action. The
convention proposed: the default for a type is its `visit-` command.

**Further arguments: partial application.** Choosing a thing fills one
parameter of every command that takes its type. Each remaining parameter is a
further choice: the frontend reads its type from the catalogue and opens a
source of that type, or takes its default. No session object in orrery is
needed; this is how orrery.el builds its prompts today.

**Which types count.** `string` and `delta` are types of value, not of thing.
A type is a type of thing when it has a source. Only those have action lists.

**Convention and declaration.** Any parameter of the type is a role by
default. A title per role ("receive a window"), or a way to hide a role that
makes no sense, would be a declared option on the command. It is not proposed
as a contract yet (Q2).

### 4.2 Visit, and the two halves of an action on an outside thing

The three prototypes implement the same procedure (inv §3.3):

```
  visit THING at PLACE with DISPOSITION

  1. find a representation     windows whose attribute TYPE = id     (WM thread, instant)
  2. if none: make one         spawn the owner's program, claim and
                               tag the new window                    (spawn claim)
  3. owner half                ask the owner to select the thing
                               inside it: activate the tab, show
                               the buffer, attach the session        (off the WM thread; may fail,
                                                                      may time out unconfirmed)
  4. window half               focus, attach or move the window
                               according to the disposition          (one WM transaction)
```

Steps 1, 2 and 4 are the same for every type. Step 3 is the only part an
integration must write, and for zmx it is empty.

Dispositions, over a thing that has representations:

| Disposition | Meaning | Window half |
|---|---|---|
| **visit** | go to where it is shown | `focus-window W CONTEXT` |
| **bring** | show its window here too, keep it elsewhere | `attach-window`, then focus |
| **show here** | have a representation already here show it | owner half only |
| **new** | make another representation here | step 2 |
| **send** | show it at another place, stay here | `carry-to-context` |

This table is `bin/desktop-picker`'s `actions()` function, generalised. It
is also the zmx picker's "go" and "attach", and the Firefox history picker's
Enter and Shift+Enter.

**How a window shows a thing.** The link is not one relationship:

| Link | Example | Lifting a window operation to the thing |
|---|---|---|
| **dedicated** | a terminal attached to one zmx session | sound: the window is the thing's and nothing else's |
| **shared** | a Firefox window with forty tabs; an Emacs frame with four buffers | moves everything in the window; sound only with the owner half, and must be named for the container |

The integration declares which link its type has. For a dedicated link the
dispositions above apply to the thing as they stand. For a shared link:

- `visit` and `show here` are sound, because the owner half selects the
  thing;
- `bring` and `send` act on the container, and their titles must say so. The
  prototype already does: "Bring frame here";
- `new` is the way to give the thing a window of its own.

Which of these to offer for a shared link is the integration's decision
(P9). One thing may also have several representations (an issue open in two
tabs); `visit` then needs a rule, and nearest-then-most-recent is the
suggestion.

Disposition does deserve an explicit place in the model, as the brief
suspects. It should not be a parameter. Each disposition is its own command
over the `window` type (`focus-window`, `attach-window`, `carry-to-context`
exist already), because they refuse for different reasons and a user binds
them to different keys. A type with a dedicated link gains them all; a type with a shared link
gains those its integration offers.

**Outcomes.** An action on an outside thing can end four ways:

- **done**;
- **refused** — nothing happened;
- **partial** — the owner half is confirmed and the window half was refused
  (the tab is selected; its window could not be focused). The outcome says
  which half completed;
- **unconfirmed** — the owner timed out and may have acted.

The last two exist in orrery.el and Panopticon and have no name in orrery.
They matter most to a caller that is not watching the screen: a program or an
agent that reads "unconfirmed" as "failed" will try again.

**Where the procedure runs.** Today it runs in the client: a Python script
takes three desktop snapshots around one focus, and elisp re-reads state
between steps (inv §3.5, §3.9). Run inside orrery, on a worker thread that
ends with one WM transaction, most of that checking disappears, because a
reference is resolved in the WM thread at the moment it is used. This is the
largest simplification on offer. It needs IMP-017.

### 4.3 Sources and candidates

A source declares, as data:

- its name and the type it yields;
- how to run it: a query in orrery, or an argv;
- whether it depends on the input (Firefox history), pages (project files) or
  refreshes (zmx);
- an optional preview command.

A source does not proxy through orrery. The frontend runs the argv itself, as
the noctalia picker does now, so a slow source cannot touch the WM thread.
Orrery's part is to hold the declaration, so that `open-picker` requests and
Emacs sources are derived from one place. Today each picker command assembles
its request by hand.

A candidate is a row of the rows protocol: `id`, `title`, `subtitle`, `mark`,
`tag`, `match`, `inactive`. That contract is accepted and proven; this
charter adopts it and adds one field, the candidate's type, so that mixed
listings can find the right actions.

**Who writes the text.** Row text is written in four languages today
(inv §3.4). The rule proposed: the source gives fields; the frontend lays
them out. A source never gives a formatted line, and a frontend never
computes a fact (the orphan mark, the context label) that the source could
have given.

**Narrowing.** Text matching and ranking stay in the frontend. Narrowing to a
source, or to the current project, is a filter on declared fields (the type;
a `project` field), not a query language.

**Composition lives in sources.** A source may read other sources and
orrery's queries, and join, group, order or subtract as it likes; it is a
Lisp function or a program, so the language for this is Lisp or whatever the
program is written in. `bin/zmx-rows` already does it: it joins `zmx list`
with orrery's `zmx-open-windows`. "Agent sessions that wait, grouped by
project, longest wait first" is one more named source, not a feature of any
picker. So a source must be as easy for another source to consume as for a
picker: declared fields, not formatted text. A frontend does only union and
filter. That keeps discovery logic out of the frontends, where it would
otherwise be written once for each.

**Mixed listings.** A desktop-wide listing is the union of several sources,
each run in its own way, merged by the frontend as results arrive. Two
candidates are the same when their type and id are equal.

### 4.4 Acting on the thing in front of you

From the focused occurrence, a set of targets can be derived without a
picker:

```
  focused occurrence
    ├─ the window                          always
    ├─ its context                         always
    ├─ the context's project               declared: context attribute
    ├─ things it represents                declared: attributes zmx, emacs-frame, …
    │    └─ what those are showing         asked: active tab, current buffer
    │         └─ what that names           inferred: URL → issue; file → project
    └─ the window's own project            declared or inferred
```

The first four lines are instant and need no owner. The lines below need an
owner call, so a menu must open with the instant targets and fill in the
rest. Ordering: most specific first (the tab before the window), which is
Embark's rule.

This needs the general relation mechanism that section 3.5 defers. The
instant part is cheap and is the suggested first experiment for it.

### 4.5 Origin

The origin is captured when an interaction opens: the seat, the current
context, the focused occurrence, the context's project and the run. The
frontend passes it back as explicit arguments when it calls an action.

Orrery already moves this way: `focus-window` takes the context to focus in
(IMP-237), and orrery.el puts the run and "here" in each row key and refuses
when they change. The principle (P6) makes that general: a command that
means "here" takes a place parameter whose default is the current context.
Opening a picker then cannot change what "here" means, because "here" was
read before the picker opened and sent back with the choice.

A caller that works in the background needs more than one "here". For an
agent told to do something in context A while the user moves on to B, four
places differ: where it was instructed, where the user's attention is now,
where it is working, and where its results should go. Two consequences:

- every action that shows something needs a form that leaves the focus
  alone. `send` and `bring` without the focus step are those forms; an action
  that has only a focus-taking form is incomplete;
- the default place of an action is the caller's origin, not the user's
  current context. A background caller must name its place.

### 4.6 Inspecting

Each question in the brief has a home in the model:

| Question | Answered by |
|---|---|
| What is this? | its type and id |
| What does orrery know about it? | its facts: attributes and WM state |
| Where did it come from? | the source that listed it; the integration that tagged it |
| How was its project found? | the evidence of the project-of relation |
| What can I do with it? | `actions TYPE` |
| Why is an action unavailable? | the refusal text from resolving the target |
| What rules affect it? | the predicates that hold for it (section 7) |

One `describe` query that prints these for a reference would serve the REPL,
the socket and every frontend.

## 5. Architectural boundaries

```
  ┌───────────── frontends: hold the session ─────────────────────────────┐
  │ noctalia picker   Emacs (Consult, Embark)   keys   REPL   CLI   agent  │
  │ matching, ranking, layout, keys, marking, the choice of next argument  │
  └──────────────▲──────────────────────────────────▲──────────────────────┘
                 │ catalogue, rows, actions          │ run argv sources
  ┌──────────────┴───────────── orrery ─────────────┴──────────────────────┐
  │ command table: types, commands, queries, source declarations           │
  │ facts: attributes, membership, focus history     predicates (pure)     │
  │ representation rule per type      dispositions (commands on windows)   │
  │ worker thread for the owner half ──▶ one WM transaction                │
  └──────────────▲──────────────────────────────────▲──────────────────────┘
                 │ asserts facts as attributes       │ owner calls
  ┌──────────────┴───────────── integrations ───────┴──────────────────────┐
  │ zmx        Emacs (orrery.el)        Firefox (Panopticon)     projects   │
  └────────────────────────────────────────────────────────────────────────┘
```

| Responsibility | Belongs to |
|---|---|
| The state of a thing | its owner |
| Types, actions, source declarations, the catalogue | orrery's command table |
| Facts about windows and contexts | orrery, as attributes; integrations assert them |
| Finding the windows that show a thing | orrery, from the type's representation rule |
| The window half of an action | orrery, as one transaction |
| The owner half | the integration |
| Listing an owner's things | the integration's source, run by the frontend or a worker |
| Matching, ranking, layout, keys, marks, session state | the frontend |
| Which project a thing belongs to | the project library, given evidence by integrations |

**Where an agent fits.** The picture puts an agent among the frontends. That
is one of its roles. The others need no new box:

| What the agent does | Its role in this model |
|---|---|
| calls commands, runs a workflow | frontend |
| watches the desktop | subscriber to the state feed |
| offers a list of findings | source |
| asserts a classification | integration |
| has sessions and objectives of its own | owner |
| writes a reusable query or command | a programmer, through config (PRD-003) |
| adds behaviour for a while, then takes it away | open (section 10) |

An agent therefore needs no treatment of its own, and the model is the
better tested for that. What it makes urgent is already listed: outcomes a
program can rely on (4.2), actions that do not disturb the user (4.5), and
who may do what (Q10).

**Does the provider vocabulary hold up?** The brief asks whether provider,
resource type, candidate source and integration are distinct. Three are:

- a **type** has many **sources** (windows, orphans and minimised windows are
  three listings of one type);
- an **integration** provides several types (Firefox: tab and URL);
- **provider** adds nothing beyond integration and is dropped.

**Packages.** Types, sources and the `actions` query belong with the command
table in `orrery.session`. The representation rule and dispositions belong in
`orrery.commands`. An integration is a separate system that uses the facade,
as `orrery/projects` is separate now; the three existing ones stay in config
until promoted.

**Extension kinds.** DEC-223 names six extension kinds and requires a new
decision for a seventh. Parameter types exist but are not among the six.
Source declarations and representation rules would be new registered things.
Whether they are new kinds, or parts of the command kind, is a governance
question this charter raises and does not answer (section 10, Q1).

## 6. Worked scenarios

Each trace says what is shared and what stays special.

**A. One picker for everything.** The union of sources `windows`, `contexts`,
`projects` (orrery queries, instant), `zmx-sessions` (argv, refreshed),
`emacs-buffers` (argv, may fail; windows still list), `firefox-tabs` (argv),
`firefox-history` (argv, input-dependent). The frontend merges as results
arrive. A key narrows to one type; another filters on the `project` field.
Enter runs each type's `visit-` command; Tab lists `actions TYPE`.
*Special:* nothing in orrery. *New work:* the picker must run several sources
at once and carry the type per row. `consult-buffer` is this, and the
`pick-desktop` prototype is two-sevenths of it.

**B. Act on what is in front of me, on a GitHub issue in Firefox.** Instant
targets: window, context, project. Asked: the active tab of the Firefox
window this window represents. Inferred: the tab's URL, and from the URL the
project, through a URL prefix the project declares (IDE-041).
*Who knows whom:* Firefox knows tabs and URLs. The project library knows URL
prefixes. Nothing knows GitHub. "Open a terminal in the checkout" is the
existing `spawn-terminal` given a project as its place. An issue as a type of
its own would be a new integration (scenario F) and is not needed for this.
*Special:* Panopticon's exposed URL has no query string, which is enough for
an issue page. Firefox's representation link is inferred from a title, so
this scenario is only as sound as that prefix.

**C. Things of the current project.** Each source gives a `project` field
where it can: zmx reports one per session; a buffer has a path, and the path
resolves through `project-for-path`; a tab has a URL prefix; a window has its
contexts' projects or its own attribute. The picker filters on the field.
*Ambiguity:* project-of returns every match with its evidence, and a
candidate shows the evidence as a mark. *Correction:* the user sets the
window's `project` attribute, which is declared evidence and outranks
inference. *Special:* nothing; but project-of must exist once, not three
times.

**D. Agents that wait for input.**

```
  zmx knows state ──integration asserts──▶ window attribute agent=blocked
                                                    │
              predicate (blocked): attribute agent = "blocked"
                                                    │
     ┌───────────────┬──────────────┬───────────────┼─────────────────┐
  picker view     bar count      focus the       decoration        notification
  (a filter on    (a query,      most recent     (window rule,     (a subscriber
   windows)        or the feed)  (IMP-049)        IMP-033)          on the feed)
```

One fact, one predicate, five consumers, and four of the five mechanisms
exist. *Special:* a session with no window has no attribute to carry the
fact. The picker of sessions still asks zmx; the bar count of windows does
not see detached sessions. That gap is real and should be stated to the user
rather than hidden: the count is of *windows* that wait.

**E. Misplaced windows.** A predicate over an occurrence: the window's
project is known, the context's project is known, and they differ. It is
evaluated per occurrence, so a window in two contexts can be right in one and
wrong in the other. An exception is a declared fact (an attribute that says
"belongs anywhere"). The predicate is three-valued: with no evidence the
answer is unknown, and unknown is never "misplaced". The same predicate
filters a picker, marks a window, and feeds `carry-to-context` one at a time
or mapped over the list. *Special:* the predicate needs the window's project
as a held fact, so integrations must assert it; a rule cannot ask Emacs.

**F. Add GitHub issues; then add an action.** The integration writes: a type
(parse an `owner/repo#n` id), one source (an argv over `gh`), a `project`
field per row, and `visit-issue` (open its URL). It gets, with no further
work: a place in the mixed picker, project narrowing, the action menu, a
verb-first prompt in Emacs and the command palette, and the socket. It gets
window operations only if something shows an issue in a taggable window,
which a browser tab is not; so `bring` does not apply, and the action list
does not offer it. Then a new generic action, say `copy-reference`: one
command per type that can do it. There is no way to write it once for all
types, and that is correct, because what is copied differs. What is shared
is the name and the key.

**G. Three frontends.** Shared meaning: types, the catalogue, source
declarations, row fields, action lists, refusals, the four outcomes. Shared
state: none; each call is complete. Frontend's own: matching, layout, keys,
marking, the order of prompts, and the origin it captured. Emacs is a special
case twice: it is a frontend, and it is the owner of buffers. As a frontend
it should list its own buffers directly and take everything else from
orrery; as an owner it answers orrery's source and owner calls for other
frontends.

## 7. Relationship to a rules engine

The brief names five things to keep apart. The model places each:

| | In this model | Constraint |
|---|---|---|
| **Fact** | WM state (membership, focus history, minimised), river-reported properties (app-id, title), attributes asserted by integrations | orrery holds it; reading it is free |
| **Predicate** | a named pure function of a window or occurrence and its facts | no I/O, three-valued |
| **Policy** | a pure mapping from predicates to derived presentation: a style, a mark, an order | derived each manage sequence, stores nothing |
| **Action** | a command | a transaction; may refuse |
| **Trigger** | what causes an action without the user | not designed here |

Knowledge about a thing has three authorities: its owner (which tab is
selected), whoever asserted it (an integration, the user or an agent says
this tab belongs to a task), and a computation (this occurrence looks
misplaced). Much of it has no window to hang on: a detached session, a URL,
a task. That knowledge stays outside orrery. The table's first row is only
the part that has been written into orrery's state (P4).

**What is shared.** Facts and predicates, fully. A predicate defined once
serves a picker filter, a query, a most-recently-used filter (IMP-049), and a
window rule's matcher (IMP-033). IMP-033 already asks for one matcher and not
two; this charter says that matcher is the predicate, and that it is the same
object a picker narrows by.

**What is not shared.** Execution. A picker pulls, once, and may be slow. A
rule is evaluated in the WM thread each manage sequence and must be pure and
cheap (ADR-003). So a rule may read only held facts. This is why P4 matters:
the way to make outside knowledge usable by a rule is for an integration to
assert it as an attribute, ahead of time. A rule never calls an owner.

**A boundary worth holding.** Policy that derives presentation (highlight,
dim, mark, order) has no state and cannot loop. Policy that changes owned
state (fold a terminal away, send a window elsewhere) is a trigger and an
action, with the hard problems the brief lists: conflict, manual override,
feedback. Orrery should build the first kind freely, and offer the second
kind only as collections the user acts on ("12 misplaced windows: send
them?") until experience shows which automatic ones are wanted.

**Open for the rules design.** Asserted facts go stale when the asserting
program dies; who clears them (section 10, Q5). Attribute keys need
namespaces so that the asserter of a fact is known. No hook machinery
(DEC-223): the manage sequence and the existing state feed are the only
moments of change.

## 8. Alternatives and tradeoffs

**A. A resource registry and graph.** Every thing is an object under a
common protocol, held in orrery, with relations as edges and a query
language over them. *For:* uniform; every scenario has an obvious shape.
*Against:* orrery would hold copies of state it does not own and must
refresh, on a thread that must not block; three of four owners give leases,
not names; it needs several new extension kinds at once; RFC-001 already
warns against "a universal graph engine early". It fails the brief's own test
for speculative infrastructure.

**B. Typed references over the command table** (this charter). *For:* reuses
four mechanisms that exist and are tested; each step is useful alone; allows
simple integrations to stay simple. *Against:* less uniform; relations stay
ad hoc until section 4.4 is built; some applicability rules are only
discovered as refusals.

**C. Protocol only: orrery stays a window manager.** Keep the rows protocol
and the socket; let each frontend compose. *For:* no new core. *Against:*
this is today, and the inventory is its result: four action tables and four
row builders. It also cannot serve rules, which need facts inside orrery.

**D. Emacs as the hub.** Consult and Embark already are this model; make
orrery one more source for them. *For:* the richest frontend exists.
*Against:* Emacs can be absent or busy (the prototype already has a
fallback); a bar, a key binding and a rule cannot go through it. D is the
right design for the *Emacs frontend* under B, not for the system.

**Tradeoffs accepted under B.**

- No common superclass: `describe` and row building are per type.
- Composite actions are not atomic across owners. The window half is; the
  outcome vocabulary covers the rest.
- Applicability is by parameter type plus refusal, so a menu may offer an
  action that then refuses (Q2).

## 9. Premises of the brief that this charter rejects or narrows

1. **A common protocol for resources.** Not needed. A type, an id and a
   scope are enough, and existing structs stay as they are.
2. **A central place for relations.** Two relations are worth making
   explicit. The rest are functions.
3. **A query language.** Not needed: joins, grouping and ordering are
   written in a source, in Lisp or in a program (4.3). What the charter does
   require is that such compositions are named sources, never frontend code.
4. **A shared interaction session.** The frontend holds it. Orrery must only
   be complete enough to drive one.
5. **Generic actions.** Only `visit` and the dispositions are generic, and
   only through the representation link. `kill`, `close`, `rename` and `copy`
   share names and keys, not code.
6. **One execution model for queries and rules.** They share facts and
   predicates and nothing else.

## 10. Open questions and deferred concepts

**Open.**

- **Q1. Extension kinds.** Are types, sources and representation rules new
  kinds under DEC-223, or parts of the command kind? Needs a decision before
  anything leaves config.
- **Q2. Applicability without running.** Is "has a parameter of the type"
  enough, with refusal as the explanation, or does a command need a declared
  condition so a menu can grey it out with a reason?
- **Q3. The default action.** A naming convention (`visit-TYPE`), a declared
  order, or left to the frontend?
- **Q4. Firefox's representation link.** It rests on a title prefix from a
  third extension. Panopticon's IDE-007 is the same question from the other
  side.
- **Q5. Stale asserted facts.** Expiry, a lease per asserter, or cleared by
  whoever notices? This is one case of a wider question: something outside
  adds a fact, a subscription, a command or a rule to the running
  environment, then disappears. Who owns what was added, how long does it
  last, and how is it withdrawn? Withdrawing what was added is not undoing
  what it did.
- **Q6. The worker for owner calls.** One per call as the project load does,
  or a shared pool; and how `unconfirmed` reaches the caller.
- **Q7. Reference text form.** Typed parameters keep `@id` and `KEY=VALUE`.
  Mixed listings need a type per row; is `type:id` wanted as a designator?
- **Q9. Declared effects.** Should a command say what it can do (move the
  focus, make a window, change another program's state) and whether a retry
  is safe? ADR-006 already classifies what a command owns. No consumer needs
  the answer yet.
- **Q10. Who is calling.** The socket has no notion of the caller or of what
  a caller may do (RSK-015 is one symptom). "Is this action applicable" and
  "may this caller do it" are two questions; this charter answers neither
  for callers other than the user.
- **Q8. Command names.** The `visit-`, `bring-`, `kill-` conventions belong
  to IMP-130 and should be settled there.

**Deferred until a concrete need.**

- Chained relations and target cycling beyond the instant targets (4.4).
- Batch actions as one transaction. Mapping in the frontend comes first.
- Named collections kept as live views (an Embark Collect or agenda
  equivalent).
- Triggers and automatic state-changing policy.
- Change feeds from owners. No owner offers one on its live path today.
- Outputs and tree positions as places.

**Belongs to other investigations.** The review of this charter proposed, and
this revision agrees, that two subjects are too large to settle here:

- *Knowledge and policy* (RFC-011): how facts held by different owners, their evidence,
  predicates and rules work together. Section 7, Q5.
- *Programmable participation* (RFC-012): how outside actors, agents among them,
  observe, compose, extend and influence the environment; contributions that
  can be withdrawn; authority. Q5, Q9, Q10.

## 11. Incremental adoption

Each step is useful alone, starts in config where it can, and tests one claim
of this charter.

| # | Experiment | Tests | Where |
|---|---|---|---|
| 1 | Project-aware spawns write a `project` attribute on the window; one `project-of` for a window, with evidence | P4; scenario C, E; mends inv §3.6 | `src/` (small) |
| 2 | zmx: a `zmx-session` type and three commands; a generic `actions TYPE` query replaces `zmx-actions` | P2, P3 | config |
| 3 | Promote `go-to-tagged-window` to a representation rule; restate the Emacs role frames and zmx on it | P5; inv §3.3 | config, then `src/` |
| 4 | zmux asserts `agent=STATE` as a window attribute; `blocked` becomes a predicate over it; reuse it in `restore-blocked` and a picker view | P4; scenario D; mends inv §3.7 | config, zmux |
| 5 | Declare sources as data; derive `open-picker` requests from them | 4.3 | config |
| 6 | The mixed picker: several sources, a type per row, narrowing keys | scenario A | noctalia plugin |
| 7 | `(targets)` at the REPL: the instant targets of the focused occurrence | 4.4 | config |
| 8 | Run the Firefox visit inside orrery on a worker; delete the snapshot checks | 4.2; P8; needs IMP-017 | `src/` |
| 9 | orrery.el: generate an Embark keymap per type from `actions TYPE` | scenario G | orrery.el |
| 10 | A small outside Lisp client, with no model in it: read the catalogue, subscribe, join orrery's state with one integration, offer the result as a source, run an action on a candidate, assert an attribute. Then give it to a coding agent and count the work it still needs | the agent roles of section 5; composition in sources | a separate program |

Steps 1 to 4 are independent and small. Step 2 is the cheapest test of the
central claim; if actions read from the command table feel wrong in use, the
charter is wrong at P3 and should change before anything else is built.

### Result of experiment 2 (2026-12-25)

Done in config (`integrations.lisp`; recorded in IMP-211). Loaded in a separate
image, not yet used in the live session.

- **Evidence.** `actions zmx-session` lists the three new commands with the
  default first. `actions window` lists only `focus-window` and
  `set-window-attributes`.
- **Inference.** P3 works where commands name their target. Most shipped
  window commands do not: they act on the focused window and take no window
  parameter. So existing types get little "for free" until P6 is applied to
  the shipped commands, which is part of IMP-130's exercise. The cost of the
  model for *orrery's own* types is larger than section 4.1 suggests.
- **Limit of the prototype.** Its `actions` query lists a command only by its
  first required parameter. P3 as revised counts every parameter of the type;
  running a command through a later parameter needs partial application in
  the picker, which the prototype does not have.
- **Also seen.** The rows protocol passes the row id, then the action id, so
  a one-line shell shim swaps them to run `orrery ACTION ID`. A promoted
  version wants the picker to accept a command name as the action id.

## 12. Questions a contributor can now answer

| Question | Answer |
|---|---|
| I am adding a picker. | Declare a source. Do not write a picker command or an action table. |
| I am integrating an application. | A type, a source, a representation rule if windows show its things, and the owner half of `visit`. Assert what rules need as attributes. |
| I am adding an action. | A command with a parameter of the type. |
| I need a list that joins or groups. | Write a source that reads other sources. Do not put it in a frontend. |
| I am writing a rule. | Find or write a predicate over held facts. If the fact is not held, an integration must assert it. |
| I am adding a frontend. | Read the catalogue; run sources; keep your own session; pass the origin back. |
| I am writing a project-aware command. | Take a place parameter that defaults to the current context; use `project-of`. |
| I am proposing an abstraction. | Name its three uses. |
