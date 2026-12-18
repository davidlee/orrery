# IMP-181: Rule traits with one slot changed: rule-traits-with, so a config can extend a rule's traits without copying every slot

## Why

The user's config (`extend.lisp`, the IMP-120 prototype) gives `master-stack` its
own `:entry` by rebuilding the traits slot by slot. `rule-traits` slots are
read-only and there was no copy-with-change, so every slot added since was
dropped silently: `:collapses` and `:style-params` (SL-036), `:refit`,
`:run-edge`, `:run-rule`. Found in SL-036's VH-2, step 4: a minimised window in a
master-stack left no bar, because without `:style-params` the rule saw no
`:bar-height` and gave each minimised child a bar 0 high. The facade did not
even export the readers of the newer slots. A missing extension point (DEC-223);
IMP-179 is the same class of break, for `plan-inputs`.

## What

`rule-traits-with TRAITS &rest CHANGES`: TRAITS with the slots CHANGES names
(as `make-rule-traits` keywords) replaced, every other kept, including slots
added later. Exported from `orrery.model` and the facade. The config then reads

```lisp
(setf (rule-traits 'master-stack)
      (rule-traits-with *master-stack-traits* :entry 'master-stack-entry-as-master))
```

## Done (2026-12-18)

`rule-traits-with` in `src/model/rule.lisp`, reading the struct's slots by
`sb-mop:class-slots`, so no list of slot names can go stale. The user's
`extend.lisp` uses it now; the live session needs a build with it before that
file is loaded again.
