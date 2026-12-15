# CHR-041: Migrate the live session's restart-state file to format 4 before reloading onto SL-032

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

SL-032 bumps the restart-state format from 3 to 4 and adds a required body key,
`:pad` (`nil`, or `(:id ID :shown BOOL :keyboard BOOL)`; SL-032 inq-1). A format-3 file starts
fresh on read (DEC-194), so reloading the running session onto SL-032's build
would lose its arrangement.

Before the user reloads, rewrite the live file in place, best effort:

- path: `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state`
- header: `:format 3` → `:format 4` (keep `:session` as is)
- body: append `:pad nil` (no pad current; the pad comes back hidden, as
  under format 3)
- write after the old orrery stops (its saver writes a final format-3 file
  at stop), then start the new one.

One-off, by hand or a throwaway script. No migration code in src (SPEC-004:
no migration exists).

## Done (2026-12-15)

A one-shot job waited for the old orrery to exit, then rewrote the file as above
before the new build read it. The user restarted at 15:54:54. All 21 contexts came
back, and orrery reported one saved window that did not. The build then saved in
format 4.
