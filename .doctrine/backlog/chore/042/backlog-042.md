# CHR-042: Migrate the live session's restart-state file to format 6 before reloading onto SL-035

SL-035 takes the restart-state format from 5 to 6 and gives each saved context a
required key, `:floats-shown` (SL-035 design § Restart state). A format 5 file
starts fresh on read (DEC-194), so reloading the live session onto that build
would lose its arrangement.

Before the user reloads, rewrite the live file once, as CHR-041 did:

- path: `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state`
- header: `:format 5` to `:format 6`; keep `:session`
- body: add `:floats-shown t` after `:visited` in every context, the pinned one
  and the pads included; a pad with it false is refused
- write after the old orrery stops, since its saver writes a last format 5 file,
  and before the new build reads it

Check the key and its place against the code as built. No migration code goes in
`src` (SPEC-004).
