# CHR-030: Config in its own package: move init.lisp off in-package orrery; file each :: reach as a gap

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

PRD-003 OQ-3: config lives in its own package and uses exported names; `::`
stays as the escape hatch. Move `~/.config/orrery/init.lisp` to its own
package (e.g. `orrery-user`, using `orrery`), and file a backlog item for
each `orrery::` reach it still needs: each is a missing extension point or a
promotion candidate. Can run before the tech spec; its gaps feed it.
