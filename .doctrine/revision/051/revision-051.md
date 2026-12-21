# REV REV-051 — reconcile SL-046

## Rationale

SL-046 makes a directional move pass whatever is next to it, and adds a second
command, join, that enters a container or stacks two windows. A scrolling strip
gets a column rule: the rule of the columns made in it. Three specs, two
requirements and six decisions still describe the behaviour before that. This
revision brings them level with DEC-400 to DEC-413 and the shipped code. It rules
nothing new.

## Reconcile narrative

- [RV-279 F-5] SPEC-002, on handlers, `master-stack`, tree edits and directional
  movement; SPEC-004, on the restart format, which had stood at 10 through formats
  11 and 12; SPEC-005, on the exports and what the policies govern.
- [RV-279 F-5] REQ-014 said a window enters a container it meets, and allowed the
  root wrap only under a rule with an axis. DEC-175 had already dropped that limit on
  2026-12-20, so this part is older drift. REQ-035 said `tree-move` enters.
- [RV-279 F-6] Six decisions get a dated note that points to the later ruling.

A revision's change rows cannot name a decision, so the six notes are written in the
same pass and have no row of their own.

SPEC-005 leaves commands to the command table, so its text gains `join` (and
`move`, which was missing) but not `join-left` and its three siblings.

## Passages, before and after

### SPEC-002 § Rule traits and handlers: the `step` row [RV-279 F-5]

Before:

> `tree-move` builds the container itself and signals an error unless

After:

> The edit builds the container itself and signals an error unless

### SPEC-002 § Rule traits and handlers: the default handlers and `overlay` [RV-279 F-5]

Before:

> child, and entry uses the near end. Across it, entry can use the most
> recent child or the last child, depending on the caller's entry policy.
> Without an axis, the default step handler uses child order and the beside and
> edge handlers have no answer. `tabbed` names

After:

> child, and entry uses the near end. Across it, entry follows the caller's
> entry policy: after the last open child (`:last`, the default) or after the most
> recent one (`:after-recent`; DEC-403). Without an axis, the default step handler
> uses child order, the beside and edge handlers have no answer, and entry is after
> the most recent open child whatever the policy. `overlay` names a step handler
> that answers nil on every side (DEC-401). `tabbed` names

### SPEC-002 § Rule traits and handlers: `tabbed` across its bar, and what reads the policy [RV-279 F-5]

Before:

> side enters at the near end of the bar (DEC-392). Directional handlers accept additional keyword
> inputs. `entry-predecessor` interprets the supplied focus history and entry
> policy (the `:history` and `:entry-policy` inputs). Its most recent child
> comes from `recent-child`, the same derivation the evaluator uses for the
> active child.

After:

> side enters at the near end of the bar (DEC-392). One from above or below enters
> after the most recent open tab, whatever the policy (DEC-403). Directional handlers
> accept additional keyword inputs. `recent-open-child` reads the focus history
> (`:history`), through `recent-child`, the same derivation the evaluator uses for
> the active child. `entry-predecessor` reads the entry policy (`:entry-policy`),
> which governs one thing: where a join puts a window into a container across its
> axis (DEC-404).
>
> Two more traits name functions that an edit calls:
>
> | Trait | Called as | Answer |
> |---|---|---|
> | `cross-rule` | `(params)` | The rule of a container made beside a child of this one (`beside-rule`). Nil leaves the choice to the edit. Only `run-h` declares it (DEC-410). |
> | `refit` | `(container from &key exit &allow-other-keys)` | CONTAINER, with its params changed so that the windows FROM showed stay where they were. It is called when children are gathered into one or spread out of one, when an item enters, when a join merges two children, and when an item leaves a child to stand beside it; then `:exit` is the side it left by. A handler must accept other keys. Only `master-stack` declares it. |

### SPEC-002 § Rule traits and handlers: the `run-h` row [RV-279 F-5]

Before:

> with one warning for that scroll (DEC-330, DEC-342). |

After:

> with one warning for that scroll (DEC-330, DEC-342). Edits read one more, `:column-rule`: the rule of a column made in the strip, else `*column-rule*` (shipped `share-v`). A root-only rule there gives `share-v` (DEC-410, DEC-413). |

### SPEC-002 § `master-stack`: the master's swap, entry, beside [RV-279 F-5]

Before:

> master's step towards a column swaps with that column's entry predecessor.

After:

> master's step towards a column swaps with that column's most recent open child,
> whatever the entry policy (DEC-404).

### SPEC-002 § `master-stack`: entry, leaving the master, and `:left-max` [RV-279 F-5]

Before:

> answering `(:replace …)` with the new order and cap. Entry, and beside the
> master, put a newcomer at the top of the column on its side if that column
> will exist once it is in; otherwise the newcomer becomes the master, as it does
> entering from above or below (IMP-120). Its
> edge handler

After:

> answering `(:replace …)` with the new order and cap. Entry is first from every
> side, so the newcomer is the master (DEC-403). Beside the master, a newcomer goes
> to the top of the column on its side if that column will exist once it is in;
> otherwise it becomes the master (IMP-120). A window that leaves the master's
> container goes to the top of the column on the side it leaves by, and is the
> master when it leaves nothing open behind. Its
> edge handler

### SPEC-002 § `master-stack`: `:left-max` follows an edit [RV-279 F-5]

Before:

> `run-h` names one handler, `run-move-edge`, which edits widths

After:

> An edit inside a master-stack keeps the open windows it does not involve in the
> column they were shown in (DEC-413). `master-stack-refit` changes `:left-max`
> to the new left count, or to `:all` when that is the whole stack, and only when
> the count shown would otherwise be wrong. Nothing is refitted when an item leaves the
> master-stack altogether, as when a window closes. A selection of several that
> includes the master can still push another window across (ISS-064).
>
> `run-h` names one handler, `run-move-edge`, which edits widths

### SPEC-002 § Tree edits: `tree-move`, `tree-join`, `travel-selection` [RV-279 F-5]

Before:

> | `tree-move` | Take one directional step within, into or out of a container. |

After:

> | `tree-move` | Take one directional step: past the neighbour, whatever it holds, or out of the container (DEC-400). |
> | `tree-join` | Take the same step, but go together with the neighbour: into an open container, or into a new stack with a window. |
> | `travel-selection` | Take a seat selection one step by either edit. Several items travel as one. Where they leave their container they stay one item, arranged as they were (`run-rule`) and with its params. They are spread out again when they never left it, when they left for an outer container of its rule, and when that rule is root-only (DEC-408). |

### SPEC-002 § Tree edits: widths [RV-279 F-5]

Before:

> | A group | The group takes the incumbent's width, nil included.

After:

> | A join | The container joined, or the new stack, has the neighbour's width and weight in its place. Inside, the joining item is at nil and weight 1, and in a new stack so is the neighbour (DEC-405). |
> | A group | The group takes the incumbent's width, nil included.

### SPEC-002 § Insertion and grouping: the column rule [RV-279 F-5]

Before:

> position. If it gets `nil`, it groups the two windows under `share-h` or
> `share-v` for that side.

After:

> position. If it gets `nil`, it groups the two under the container's `cross-rule`
> answer, which in a strip is the column rule, else under `share-h` or `share-v` for
> that side. So a split, an edge drop and a window leaving an embed (a leaf that shows
> another context) make a strip's columns by the column rule, as a join does.
> `tree-group` and a drop on a title or tab bar do not ask it (DEC-411).

### SPEC-002 § Directional movement: a move passes, a join enters or stacks [RV-279 F-5]

Before:

> **Directional movement.** First ask the window's container for a step.
> A step to a window reorders siblings, keeping their weights. A step to a
> container enters it at the container position its entry handler gives.

After:

> **Directional movement.** `tree-move` and `tree-join` share one path,
> `tree-travel`, and differ only where a step names a sibling. First ask the
> window's container for a step. A move passes the sibling it names, a window or a
> whole container, and the siblings keep their weights (DEC-400). For a join it
> depends on the sibling:
>
> | Sibling | Join |
> |---|---|
> | An open container | Enters it, at the container position its entry handler gives. |
> | A window | Makes a new stack in its place, the sibling first (DEC-406). The stack's rule is the container's `cross-rule` answer, else the share rule across the direction of travel. |
> | A window, where the container shows one child at a time | Passes it, as a move does (DEC-407). |
> | A minimised item, or an embed | Passes it (DEC-402, DEC-409). |
>
> The container the two share takes the earlier of their two slots, so a pair with a
> master is the master (DEC-407). A new stack that would stand for its container
> inside one of the stack's own rule is merged into that one (DEC-413).

### SPEC-002 § Directional movement: the wrap [RV-279 F-5]

Before:

> with weight 1. With neither a step nor a climb, a move wraps the root: a new root

After:

> with weight 1. With neither a step nor a climb, a move or a join wraps the root: a new root

### SPEC-002 § Directional movement: `tabbed` and `overlay` [RV-279 F-5]

Before:

> Inside `tabbed`, a move follows the tab bar, which is drawn across (DEC-392).

After:

> Inside `tabbed`, a move or a join follows the tab bar, which is drawn across (DEC-392).

### SPEC-002 § Directional movement: a container tab [RV-279 F-5]

Before:

> first, and from above or below after the recent tab. A step onto a tab that
> holds a container enters it. Only tabbed's

After:

> first, and from above or below after the recent tab. A move passes the next tab,
> whatever it holds. A join goes into a tab that holds a container. Only tabbed's

### SPEC-002 § Directional movement: `overlay` [RV-279 F-5]

Before:

> still wraps on every side. `overlay` keeps child order on every side.

After:

> still wraps on every side. A move or a join leaves an `overlay` on every side (DEC-401).

### SPEC-002 § Plan queries and operations: the policy a command passes [RV-279 F-5]

Before:

> the primary seat's effective history (DEC-032). Directional move instead
> passes the invoking seat's history and the entry policy (`*entry-policy*`)
> to the tree handlers.

After:

> the primary seat's effective history (DEC-032). Move and join instead
> pass the invoking seat's history and the entry policy (`*entry-policy*`)
> to the tree handlers. The policy changes only a join.

### SPEC-002 § Concerns: handler fallback [RV-279 F-5]

Before:

> - **Handler fallback (REQ-035).** In a directional move, a missing step
>   starts a search using ancestor beside handlers. During beside insertion,
>   a missing beside answer creates a group in place.

After:

> - **Handler fallback (REQ-035).** In a move or a join, a missing step
>   starts a search using ancestor beside handlers. During beside insertion,
>   a missing beside answer creates a group in place, by the `cross-rule` trait
>   where the container's rule has one.

### SPEC-004 § Format: the example header [RV-279 F-5]

Before:

> (:orrery-restart-state :format 10 

After:

> (:orrery-restart-state :format 12 

### SPEC-004 § Format: params and items [RV-279 F-5]

Before:

> CHILD     (WEIGHT MARKS WIDTH ITEM)      WIDTH: ratio | integer | nil
> ITEM      identifier | :gone | tree

After:

> PARAMS    (RULE-KEY (KEY VALUE ...) ...)  VALUE: plain data | (:rule PACKAGE-NAME . SYMBOL-NAME)
> CHILD     (WEIGHT MARKS WIDTH ITEM)      WIDTH: ratio | integer | nil
> ITEM      identifier | :gone | (:embed CONTEXT-ID) | tree

### SPEC-004 § Format: what a param may hold [RV-279 F-5]

Before:

> Encoding is total and never signals. A param entry that is not plain data
> is dropped, and

After:

> Encoding is total and never signals. A param's value may be plain data or a
> **saved rule**: a symbol with a home package, such as a strip's `:column-rule`, is
> written as its two names under `:rule`, in a dotted list, which no plain data is.
> Only a param's whole value is saved so, not a symbol inside a list. Any other
> param is dropped, and

### SPEC-004 § Format: the number, the formats read [RV-279 F-5]

Before:

> **Format.** `+restart-state-format+` is 10. Every change to a saved shape
> bumps it (DEC-194). Files of formats 8 and 9 are read as they are
> (`restart-format-readable-p`): a body of format 9 is one of format 10 whose

After:

> **Format.** `+restart-state-format+` is 12. Every change to a saved shape
> bumps it (DEC-194). Files of formats 8 to 11 are read as they are
> (`restart-format-readable-p`): a body of format 11 is one of format 12 with no
> saved rule in its params, a body of format 10 is one of format 11 with no embed,
> a body of format 9 is one of format 10 whose

### SPEC-004 § Format: the history [RV-279 F-5]

Before:

> 10 when a context gained `:style` (IMP-192).

After:

> 10 when a context gained `:style` (IMP-192);
> 11 when a tree could hold an embed (SL-043); 12 when a param could hold a saved rule (SL-046, DEC-410).

### SPEC-004 § Reading at start: the table of cases [RV-279 F-5]

Before:

> | Another format, not 8 | fresh start

After:

> | A format other than 8 to 12 | fresh start

### SPEC-004 § Reading at start: repairs [RV-279 F-5]

Before:

>   reported with its container's id (DEC-194).

After:

>   reported with its container's id (DEC-194). A param that holds a saved rule which
>   does not resolve is left out, with a note, so a strip then follows `*column-rule*`.

### SPEC-004 § Decisions [RV-279 F-5]

Before:

>   DEC-353 (format 9, a floating container),

After:

>   DEC-353 (format 9, a floating container), DEC-410 (format 12, a saved rule),

### SPEC-005 § The exports: rules [RV-279 F-5]

Before:

> `rule-traits-entry` `rule-traits-mirror`

After:

> `rule-traits-entry` `rule-traits-cross-rule` `rule-traits-mirror`

### SPEC-005 § The exports: rules, the variable [RV-279 F-5]

Before:

> `default-beside` `default-entry` |

After:

> `default-beside` `default-entry` `*column-rule*` |

### SPEC-005 § The exports: the commands layer [RV-279 F-5]

Before:

> and the functions `set-rule`, `group-span`,

After:

> and the functions `move`, `join`, `set-rule`, `group-span`,

### SPEC-005 § Placement policies [RV-279 F-5]

Before:

> `context-new-window-policy`. The entry policy is `:after-recent` or `:last`, in
> `*entry-policy*`. A one-shot

After:

> `context-new-window-policy`. The entry policy is `:last` (the default) or
> `:after-recent`, in `*entry-policy*`. It says where a join puts a window into a
> container across its axis, and nothing else (DEC-404). The column rule is a rule's
> name and not a keyword: what a scrolling strip makes its columns of, in
> `*column-rule*`, or for one strip in its root's `:column-rule` param (DEC-410).
> A one-shot

### SPEC-005: the table of defaults [RV-279 F-5]

Before:

> | Policies | `*new-window-policy*`, `*entry-policy*` | `setf`; per context, `context-new-window-policy` |

After:

> | Policies | `*new-window-policy*`, `*entry-policy*`, `*column-rule*` | `setf`; per context, `context-new-window-policy`; per strip, its root's `:column-rule` param |

### SPEC-005 § Decisions [RV-279 F-5]

Before:

> - Policies today: DEC-065, DEC-097.

After:

> - Policies today: DEC-065, DEC-097, DEC-404, DEC-410.

### REQ-014 criterion 3, and a new one after it [RV-279 F-5]

Before:

> place on that side; it enters a neighbouring container it meets; otherwise it climbs to the nearest ancestor with a place beside it. A rule with neither an axis nor a direction handler orders by next/previous.",

After:

> place on that side, past whatever is next to it, a window or a whole container; otherwise it climbs to the nearest ancestor with a place beside it. A rule with neither an axis nor a direction handler orders by next/previous.",
>   "A window joins by direction what is next to it in its container: it enters an open container, and stacks with a window. It passes a minimised item, an embed, and a window in a container that shows one child at a time. With nothing next to it, a join does what a move does.",

### REQ-014 criterion 6 [RV-279 F-5]

Before:

> With a container outlined, move, swap, promote and demote act on that container

After:

> With a container outlined, move, join, swap, promote and demote act on that container

### REQ-014 criterion 7 [RV-279 F-5]

Before:

> A move with no place in any container, in a root whose rule has an axis (`share-h`, `share-v`), across that axis, puts the item beside the whole arrangement on that side when another window remains outside it; in every other case such a move leaves the tree unchanged.

After:

> A move or a join with no place in any container puts the item beside the whole arrangement on that side, when another window remains outside it. It leaves the tree unchanged when none remains, when the side runs along the axis of the root's rule, and when that rule is allowed only at the root (a scrolling strip).

### REQ-035 criterion 5 [RV-279 F-5]

Before:

> tree-move enters a container that a step answer names.

After:

> tree-move passes what a step answer names, and tree-join asks what it is.

## Notes added to the six decisions

### DEC-024 [RV-279 F-6]

> These parts no longer hold:
>
> - "It names a sibling that is a container: W leaves P and enters it." A move passes the container (DEC-400). Entering is what the second command, join, does.
> - The overlay's step in child order. An overlay has no step, so W leaves it on every side (DEC-401). A rule with neither axis nor handler keeps the order.
> - Entry by the entry policy. `:last` is now the default, and it places only a window that joins a container across its axis. A rule with no axis takes the newcomer after its most recent open child, whatever the policy (DEC-403).
> - The master-stack's entry and swap. A newcomer is the master from every side (DEC-403), and the master swaps with the most recent window of the column, whatever the policy (DEC-404).
>
> The climb, the handler questions and the weights stand, for join too.

### DEC-026 [RV-279 F-6]

> The hint's container-making case no longer always takes its rule from the side. In a scrolling strip it takes the column rule: the root's `:column-rule` param, else `*column-rule*` (DEC-410). Split, edge drops and join follow it. `tree-group` and the `group` commands do not: their rule is still the argument, by side as here (DEC-411).

### DEC-030 [RV-279 F-6]

> The default root keymap gains `join-<side>`, on Super+Shift+Alt+arrow and on Super+Ctrl+arrow (DEC-412).

### DEC-175 [RV-279 F-6]

> A join with no place wraps the root, or is refused, exactly as a move is: both run through `tree-travel`. An overlay now has no step (DEC-401), so a move or a join in an overlay root wraps on every side at once and no longer walks the child order first.

### DEC-221 [RV-279 F-6]

> The strip's root also holds `:column-rule`, the rule of the columns made in it (DEC-410). Its default is the variable `*column-rule*`, not a style value, because tree edits see no style.

### DEC-392 [RV-279 F-6]

> "A step onto a tab that holds a container enters it" now holds for join only. A move passes the tab, whatever it holds (DEC-400). From above or below, a join lands after the most recent open tab whatever the entry policy (DEC-403, as amended). The rest stands, for both commands.

