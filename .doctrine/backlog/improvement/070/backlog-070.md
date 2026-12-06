# IMP-070: Default keymap: media, brightness, lock, display power and screenshot keys

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised by the user 2026-12-06, comparing orrery's default root keymap with
their umbriel binds (`~/.config/umbriel/keybinds/{media,system}.toml`). These
need no new feature: each is a `spawn` of an external program.

## Sketch

Commands that only run a shell command become one table, so a key listing
shows a name and a docstring (IMP-019's objection to anonymous lambdas), and
`spawn-terminal` and `toggle-bar` move onto it:

```lisp
(define-shell-commands
  (spawn-terminal   "foot"                        "Start a terminal, foot.")
  (toggle-bar       "noctalia msg bar-toggle"     "Hide noctalia's bar, or show it again. …")
  (raise-volume     "noctalia msg volume-up"      "Raise the output volume.")
  (lower-volume     "noctalia msg volume-down"    "Lower the output volume.")
  (toggle-mute      "noctalia msg volume-mute"    "Mute the output, or unmute it.")
  (toggle-mic-mute  "noctalia msg mic-mute"       "Mute the microphone, or unmute it.")
  (toggle-playback  "noctalia msg media toggle"   "Play or pause the active player.")
  (previous-track   "noctalia msg media previous" "Skip to the previous track.")
  (next-track       "noctalia msg media next"     "Skip to the next track.")
  (raise-brightness "noctalia msg brightness-up 5"   "Raise display brightness.")
  (lower-brightness "noctalia msg brightness-down 5" "Lower display brightness.")
  (lock-session     "noctalia msg session lock"   "Lock the session.")
  (toggle-display-power "wlopm --toggle '*'"      "Turn every output off, or on again.")
  (screenshot-area  "grim -g \"$(slurp)\""        "Capture a region chosen with the pointer.")
  (screenshot       "grim"                        "Capture every output."))
```

| key | command |
|---|---|
| XF86AudioRaiseVolume / LowerVolume / Mute / MicMute | raise-volume / lower-volume / toggle-mute / toggle-mic-mute |
| XF86AudioPlay, XF86AudioPause | toggle-playback |
| XF86AudioPrev / XF86AudioNext | previous-track / next-track |
| XF86MonBrightnessUp / Down | raise-brightness / lower-brightness |
| Super+Alt+l | lock-session |
| Super+Ctrl+p | toggle-display-power |
| Print / Ctrl+Print | screenshot-area / screenshot |

All keys are free in every shipped keymap.

## Caveats

- Tool choice: noctalia gives an OSD and follows `toggle-bar`'s precedent, but
  couples defaults to one shell. Neutral alternative: wpctl, playerctl,
  brightnessctl (not installed here).
- No key repeat: holding a volume key steps once (IMP-072).
- Display power: wlopm needs river to offer wlr-output-power-management
  (unverified). Toggle, because no input wakes the outputs (IDE-018).
- Lock: these keys work under a lock only because every binding does
  (RSK-007). RSK-007's allow-list must include them.
- A window screenshot (umbriel `Alt+Print`) needs window geometry (IMP-073).

## Outcome (2026-12-06)

User chose noctalia for the defaults ("the default binds are designed for me
only until they aren't"). Implemented as sketched in `sktnrrmk`
(src/commands/commands.lisp): `define-shell-commands`, exported from the
facade so an init file can name its own shell commands. Tests: a shell command
spawns its line and carries its docstring (t/commands.lisp). Gate, lint and the
perturbation run green. The user's workspace and personal keys went to their
own init.lisp, as lambdas until IMP-019.
