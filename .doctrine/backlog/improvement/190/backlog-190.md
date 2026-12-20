# IMP-190: Check a bound call's argument values against the command's parameter types

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

Binding a call checks the number of its arguments, not their values (IMP-019).
Seen 2026-12-20 in the user's config: `(minimise-tier others)` was bound without
a warning. The command compares its argument with `:others`, so the symbol
`others` never matched, and the key minimised the focused window as well. The
press gave no error either: it did the wrong thing.

The slip is easy to make. The same command through the control socket takes the
text `others`, which its parameter type parses into `:others`. A key's arguments
skip that step.

## Proposal

`warn-broken-target` (`src/session/keymaps.lisp`) already runs when a key is
bound. For a command in the command table it could also test each argument
against the parameter's type, and warn.

What is missing: a `parameter-type` (`src/model/control.lisp`) has only `parse`,
from a JSON value, and `resolve`, on the WM thread. Neither says which Lisp
values are valid.

## To decide

- **How a type says so.** A third option on `define-parameter-type`, a predicate,
  is the direct one. For a type over a fixed list of names (tiers, pad modes, the
  config's minimise scopes) the list itself would give both the parser and the
  predicate.
- **A type with no predicate** goes unchecked, so the option can be added one type
  at a time.
- **Plain functions**, such as `group-span`, declare no types and stay unchecked.

Related: IMP-085 (a non-string argument to a string parameter).
