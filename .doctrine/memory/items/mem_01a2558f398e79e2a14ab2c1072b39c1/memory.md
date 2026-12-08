A rule is a symbol with a function and traits: `rule-placements` calls
`(container-rule container)` and never consults a registry, and `*rules*` is a
plain `defvar`. Registration from `~/.config/orrery/init.lisp` needs exactly
four names, and **all four are exported by `ORRERY`** (checked with
`find-symbol` … `EXTERNAL`): `placement`, `make-rule-traits`, `(setf
rule-traits)`, `*rules*`. A prototype rule therefore needs no `::` reach.

```lisp
(defun my-rule (children params rect active) …)
(unless (member 'my-rule *rules*) (setf *rules* (append *rules* '(my-rule))))
(setf (rule-traits 'my-rule) (make-rule-traits :axis :vertical :transparent-p t))
```

**Footgun: the symbol is package-sensitive.** A command defined in `ORRERY`
reads `set-rule 'my-rule` as `ORRERY::MY-RULE`, and `encode-rule` writes
`("ORRERY" "MY-RULE")` for the restart. So the config's `defun` must be in
`ORRERY` (the file's `(in-package #:orrery)` does this) — a rule defined in
`CL-USER` is a different symbol and `set-rule` finds no function.

What DEC-223's *rules* kind adds is shape, not ability: a name, a documented
contract, a stability mark, and a check that the symbol names a function
(`set-rule` stores any symbol). Prototyped by IDE-021's concertina.

Only geometry is reachable this way. The bar/chrome model is not: a container
entry carries one `reserve` rect and `placed-bars` derives one bar per
container.
