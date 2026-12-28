# ISS-063: Master-stack ignores the master's own weight, so grouping the master with a stack window can build up weight unseen

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Left over from ISS-062. `master-stack` sizes the master by `:ratio` and ignores
its weight (`src/model/builtin-rules.lisp`, `master-stack`), but uses the stack
children's weights, so it is not a `weightless-p` rule. Grouping the master with
a stack window sums both weights. The sum shows only when that child later
becomes a stack child. Found by reading; not reproduced.

## Reproduction (2026-12-28, headless)

```
(master-stack m a b)
(master-stack ((share-v m a) 2) b)        group m with a: the weights are summed
(master-stack (m 2) a b)                  a leaves: m inherits the 2, unseen
(master-stack ((share-v (m 2) a) 3) b)    again: m gets 2/3 inside the group
(master-stack (m 3) a b)
(master-stack n (m 3) a b)                n becomes the master: m takes 3/5 of the stack
```

Only `tree-group` (the `group` commands and a grouped selection) leaks. A join does
not: `tree-joined` gives the group its target's weight alone. From the stack's side,
grouping m with b where b keeps its place gives a stack group of weight 2, half of
which is the master's, which showed nowhere.

## Fix (agreed and built 2026-12-28)

A group with the master in it lets no weight in, as under a `weightless-p` rule
(ISS-062): it takes the incumbent's weight alone and its members start at 1. A group of
stack windows alone still sums and keeps weights. `weightless-p` may name a function
(container members), as the other traits do; `master-stack`'s answers whether the master
is among the members, sharing that test with `master-stack-run-rule`. `:keep-weights`
stays for run edits. Amends DEC-026 and SPEC-002.

Weight that had already built up stays until the window is equalised or grouped again.

Cost: stack windows of unequal height grouped together with the master start even.
