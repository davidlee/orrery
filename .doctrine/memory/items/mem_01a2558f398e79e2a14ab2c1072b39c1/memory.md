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

**The symbol is package-sensitive.** The config defines its own package,
`orrery-user`, so the rule, its `set-rule` or `apply-rule` calls and its bindings
must all be read there. `encode-rule` saves `("ORRERY-USER" "GRID")`, and that
restores: saved rules are resolved after the init file has loaded, so the package
exists (checked with `orrery quit` and a new start, 2026-12-28, IMP-256). A rule
read in another package is a different symbol, and `set-rule` stores it without
a check.

`~/.config/orrery/grid.lisp` (IMP-256) is a worked example with step and beside
handlers and no `::` reach.

What DEC-223's *rules* kind adds is shape, not ability: a name, a documented
contract, a stability mark, and a check that the symbol names a function
(`set-rule` stores any symbol). Prototyped by IDE-021's concertina.

Only geometry is reachable this way. The bar/chrome model is not: a container
entry carries one `reserve` rect and `placed-bars` derives one bar per
container.
