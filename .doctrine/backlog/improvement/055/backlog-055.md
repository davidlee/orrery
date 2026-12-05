# IMP-055: Rule params declared: name, type, default, range, so set-param validates and a query can enumerate them

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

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
