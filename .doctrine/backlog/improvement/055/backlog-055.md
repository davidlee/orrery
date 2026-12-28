# IMP-055: Rule params declared: name, type, default, range, so set-param validates and a query can enumerate them

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-28)

SL-039 is done: the defaults half. Each rule's defaults are in `*rule-defaults*`, read with
`rule-defaults` and set with `(setf rule-default)`; the `getf` fallbacks are gone. Left:
declare each param's name, type and range, check them in `tree-set-param` and in the
defaults' setters (a misspelt key is silent today), and a query that lists them.

## Where it stood (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** item status started; SL-039 in design, takes only the defaults half (slice-039.md:15, 71) [read]; no `declare-params` in src [read]; `tree-set-param` accepts any key (src/model/tree.lisp:1124-1135) [read]; params remain plists (tree.lisp:538-550) [read]; `master-ratio` (src/model/builtin-rules.lisp:82) and `tab-reserve` (426) still use `getf` fallbacks [read]; IMP-023 and IMP-035 done [read].
- **Left:** declare per-rule param schemas (name/type/default/range), validate in `tree-set-param`, expose enumerating reader via facade.
- **Out of date in the text below:** accurate; IMP-023 and IMP-035 cited as related/prerequisite are now done.


From `docs/GLIVER-VS-ARGEN.md` §5.5 and §5.8, re-read against the tree as built.

A container's params are a bare plist. `tree-set-param` accepts any key;
`master-ratio` reads `:ratio` with `getf` and a default; `tab-reserve` reads
`:bar-height` the same way. A parameter that a rule does not know is set and
then silently ignored.

The note puts this against argen, where `layout set` and `config set` return
`UnknownLayoutParam` / `UnknownConfigParam` to the caller, and where parsing is
generic so every layout's parameters are addressed the same way. The
consequence that matters is not the error message; it is that a *documented*
parameter surface exists — enumerate the keys, their types, defaults and legal
ranges, and a query can list them, a `layout set` verb can validate against
them, a describe command can print them, and a typo is reported instead of
vanishing.

Shape to consider, from the note:

```
(declare-params master-stack (:ratio :rational 1/2 (0 1))
                           (:bar-height :integer nil nil))
```

where the declaration is on the rule symbol beside its `rule-traits`, so a
redefined rule carries its own declaration and the REPL stays the source of
truth. Validation belongs at the one writer of params (`tree-set-param`), and
the enumerating reader belongs to the facade (IMP-035) for the control surface
(IMP-056) to use.

Not this item: *which* keys a container keeps across a rule switch. That is
IMP-023, and it comes first — a per-rule declaration means nothing while two
rules share a key name and the plist survives a switch.

Trigger: before IMP-056 exposes `set-param` outside the process, and before a
second rule takes params (IMP-051).

## Relations

- `after` IMP-023.
- References IMP-035, IMP-056, SPEC-002, ADR-004.
