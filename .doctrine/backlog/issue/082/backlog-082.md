# ISS-082: The facade does not export the readers a classifier needs: window-attributes, window-id, attachable-windows, and no reader gives one attribute of a window

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the RFC-011 config prototype (`~/.config/orrery/classify.lisp`,
2026-12-25). A classifier is a function of a window that reads its held facts
(RFC-011, "Signatures": the interface is the set of exported readers). The
config's package uses `orrery`, the facade, and has to write three names with
their package:

- `orrery.wm:window-attributes`
- `orrery.wm:window-id`
- `orrery.wm:attachable-windows`

`window-title`, `window-app-id` and `windows-with-attribute` are the
facade's already.

No reader gives one attribute of a window. The config defines its own:

```lisp
(defun attribute (window key)
  (cdr (assoc key (orrery.wm:window-attributes window) :test #'string=)))
```

`integrations.lisp` writes the same `assoc` inline twice. A reader of this
shape in orrery would also let a later change to the record's representation
pass unnoticed by config.

Also internal, and reached by `restore-blocked`:
`orrery.commands::restorable-occurrences`. It was already noted as a gap in
the config before this prototype.

Same family as ISS-070 (parameter types) and ISS-074 (the windows query).

## Two more reaches, 2026-12-25

`project-of` now infers from the window's context, not from a title:

- `orrery.wm:window-contexts`, not the facade's;
- `orrery.commands::context-project-id`, internal. The facade has
  `current-project-id` for the current context only.

## One reader delivered by SL-056 (2026-12-26)

The facade exports `window-attribute`, which gives one attribute of a window. The
config's own helper is gone. Still missing: `window-id`, `attachable-windows`,
`window-contexts`, `context-project-id` and `restorable-occurrences`.
