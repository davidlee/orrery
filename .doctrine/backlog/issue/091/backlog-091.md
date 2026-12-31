# ISS-091: A refusal that names a window or a context prints the whole struct

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 PHASE-06; it predates that slice.

`window` (`src/wm/wm.lisp`) and `context` (`src/wm/context.lisp`) are structs without a `print-object` method. A refusal
that prints one with `~A` therefore prints every slot, and through them the trees and the window manager's other objects:
the notification runs to pages. Examples are the refusals of `move-window` and its family in `src/wm/membership.lisp` and
of the send commands in `src/commands/tiers.lisp`.

`monitor` (`src/wm/monitor.lisp`) has a method that prints its id, which could be copied. DEC-090 rejects a compact printer
for containers, so that a nested tree prints in full at the REPL; it says nothing of windows or contexts.
