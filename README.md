<h1><img src="./orrery-logo.svg" alt="Orrery" width="480"></h1>

A contextual, task-oriented, hierarchical tiling window manager written in Common Lisp, for the
[river](https://codeberg.org/river/river) compositor. You can modify Orrery live in a REPL.
Terminate it to force a cold restart; it rehydrates itself and continues with everything
just as it was, with the most recent code running.

Detach windows you don't need for a while. Reattach them to multiple contexts, with
independent properties: occurrence is not identity. Alter layouts non-destructively. Redefine
Orrery's behaviour while it runs. Adapt the firmament to your needs.

![orrery](./orrery.jpg)

## Requirements

[river](https://codeberg.org/river/river) 0.5 or later draws the screen and reads the
keyboard and mouse. Orrery decides where the windows go, over river's
`river-window-management-v1` protocol. [Install](#install) has the packages and the
optional programs.

## Status

Solid enough for daily use (once set up), and extensive live prototyping without session loss.

Currently supported:

- interactive REPL
- style & keybinding config; dynamic extension
- i3 / sway style tiling
- toggle windows between float / tile
- layout rules (nesting):
  - vertical & horizontal split
  - tabbed
  - monocle
  - master-stack (with 1 stack, or centered)
  - accordion
  - scrolling (w/ animated camera)
- navigation (keeb / mouse):
  - focus
  - movement
  - resize
  - group, split, wrap neighbour
  - selection (parent/child traversal; a run of siblings, extended and grouped)
  - span operations
  - tree picker
  - detach windows
  - pick & attach a window
  - reattach all "orphans"
  - rename & move contexts live
  - command picker
  - fuzzy find & attach windows to multiple contexts
- zoom (toggle maximise; fullscreen)
- MRU fast application / context switching
- 'raise or run'
- session restore
- several displays, each with its own layout; unplug one and plug it back
- project-aware contexts

integrations:

- orrery cli (all commands, layout introspection; JSON support)
- streaming event API for consumers (orrery subscribe)
- set & retrieve arbitrary metadata on windows / contexts for integrations
- command palette includes user-defined functions
- 'claims' identify launched windows for targeting
- BYO:
  - launcher (vicinae, etc)
  - bar (noctalia, waybar, ...)
- noctalia for:
  - notifications (orrery shows its own messages when noctalia doesn't)
  - themes
  - wallpaper
  - idle lock / greeter
  - media keys / OSD
- custom noctalia pickers
  - noctalia pickers with visual preview:
    - switch context
    - attach window
    - jump / current context tree view
  - keybindings / keymode help
  - command palette
  - rename context
  - fuzzy-find-in-project
- screensharing, etc works for me (tm)
- emacs (via SLYNK/SLIME)

## Install

There is an Arch package and a Nix package. Neither is published yet: you build it from
this repository. Both add a session named Orrery to your login screen, and bring river
and foot, a terminal. SBCL, the Lisp compiler, is needed to build orrery but not to run it.

### Arch Linux

In a checkout, with `base-devel`, `git` and `python` installed:

```sh
python packaging/archive.py packaging/orrery-0.1.0.tar    # fetches the Lisp libraries
cd packaging
makepkg -sic
```

### NixOS

Give your flake this repository as an input, `orrery.url = "git+file:///path/to/orrery"` for
a checkout, and pass it to a module:

```nix
{ pkgs, orrery, ... }:
let
  package = orrery.packages.${pkgs.stdenv.hostPlatform.system}.orrery;
in {
  services.displayManager.sessionPackages = [ package ];
  environment.systemPackages = [ package ];              # the orrery command
  environment.pathsToLink = [ "/share/orrery" ];         # the examples and plugins
}
```

With these settings, read `/usr/share/orrery` below and in the other pages as
`/run/current-system/sw/share/orrery`.

### First login

If your keyboard isn't laid out as in the US, [set its layout](docs/session.md#keyboard-and-monitors)
first.

1. Log out, and choose Orrery at the login screen. Without a login screen, run
   `orrery-session` at a console.
2. You see an empty screen. Press Super+Return for a terminal, and again for a second
   one: they are tiled. If nothing happens, Ctrl+Alt+F3 gives you a console, where you can
   read [the log](docs/session.md#the-log), `~/.local/state/orrery/session.log`.
3. To log out, run `orrery exit-session` in a terminal. It closes every program.

Some keys to get going, all with Super:

| key | does |
|---|---|
| Return | another terminal |
| arrows | move focus |
| Shift+arrows | move the window |
| w | cycle the layout |
| Page Down / Page Up | next / previous context, a workspace with a name |
| q | close the window |
| Ctrl+Shift+F12 | restart orrery; your windows stay |

The [key reference](docs/keys.md) has the rest.

The session needs no configuration. The next two steps make it a desktop.

### Copy the examples

```sh
install -D -m 644 /usr/share/orrery/examples/init.lisp ~/.config/orrery/init.lisp
install -D -m 755 /usr/share/orrery/examples/ready ~/.config/orrery/ready
```

These commands replace any files you already have there.

- `init.lisp` holds your settings and keys. The example changes nothing until you edit
  it. It shows how to replace a key, remove one and choose the terminal, and which
  program each key needs.
- `ready` is a script that runs each time orrery starts. The example starts noctalia, the
  next step. It must be executable, as `-m 755` makes it. See
  [the ready hook](docs/session.md#the-ready-hook).

Super+Ctrl+Shift+F12 restarts orrery with what you changed.

### Add noctalia

Orrery only manages windows. The keys it ships expect
[noctalia](https://docs.noctalia.dev/noctalia/getting-started/installation/), a desktop
shell, and **we strongly recommend it**. Without it you have no

- bar, launcher, notifications or wallpaper;
- picker for windows, contexts and commands, or help for the keys;
- working volume, brightness or media keys.

1. Install noctalia 5.8.0 or later. Arch has it: `pacman -S noctalia`.
2. Copy the example `ready` as above, and press Super+Ctrl+Shift+F12. The bar appears.
3. [Add orrery's plugins](contrib/noctalia/README.md#install-from-a-package) for the pickers
   and the key help. Super+Shift+slash then shows every key.

Super+Ctrl+Shift+l locks the screen with noctalia, or with swaylock if noctalia is missing
or fails. **With neither installed the screen can't be locked**, and orrery says so. On
NixOS, swaylock also needs `security.pam.services.swaylock = {};`, or it can't unlock.

### Other programs

We also strongly recommend [Ghostty](https://ghostty.org) as the terminal. A line in the
example `init.lisp` puts it on Super+Return.

Some keys need a program of their own, such as grim and slurp for a screenshot. Press one
whose program is missing, and orrery names it on screen.

To share the screen, install [the portals and a menu](docs/session.md#sharing-the-screen).

### Upgrade

Build and install the new version in the same way, then log out and in. Your own files in
`~/.config/orrery` are left alone.

### What stock river lacks

The Nix package runs a [fork of river](flake.nix) that offers more than river's own
releases. With river 0.5, as on Arch:

- **Bindings on the wheel do nothing**, such as Super+wheel to change context. Each time
  orrery starts, one warning in the log names the 12 it left out. It is harmless.
- **A window can miss the context meant for it.** Orrery can send the window of a program
  it starts to a context, and tag it: see [windows you spawn](docs/layout.md#windows-you-spawn).
  It knows the window by its process. When a program that was already running opens it, as
  browsers do, orrery needs the activation token that only the fork passes on.
- **The bar doesn't show contexts.** river 0.5 has no way to pass them to it.
- **A program that stops answering can make everything stutter.** river waits for it for
  100 ms at every change of the layout or of the window under the pointer. If the
  pointer stutters as it crosses windows, close the program that hangs.

### Emacs

[orrery.el](https://github.com/davidlee/orrery.el) runs orrery's commands and queries from
Emacs. It has a repository of its own and is in neither package. To change orrery's code
while it runs, [attach SLY](docs/session.md#attaching-emacs).

## Try it from a checkout

This needs Nix with flakes. The dev shell (`nix develop`, or direnv) brings
SBCL, the Lisp libraries, river and foot.

The safe way to look around is a nested river: a compositor in a window on
your existing desktop.

```sh
just nested    # prints the nested session's WAYLAND_DISPLAY;
               # `just nested 2` has two displays
```

Then, from a Lisp REPL started in this directory (SLY, or plain `sbcl`):

```lisp
(asdf:load-system "orrery")
(orrery:start :display "wayland-1")   ; the name `just nested` printed
(orrery:spawn "foot")
(orrery:spawn "foot")
```

You now have two terminals, tiled. The keys [above](#first-login) work here too.
`(orrery:stop)` ends it.

## Change it while it runs

This is the reason orrery is written in Lisp. The window manager you're
looking at is the program in your REPL, so you can inspect it, rebind keys or
restyle it without restarting anything:

```lisp
(orrery:bind "Super+t" 'orrery:spawn-terminal)
(orrery:set-style :inner-gap 12)
(orrery:call-in-wm (lambda () (orrery:wm-windows orrery:*wm*)))   ; what's open?
```

Layouts are ordinary functions that you can redefine under running windows;
[layout](docs/layout.md) shows how to write one. In a checkout, after editing
orrery's own source, `(asdf:load-system "orrery")` loads the changes into the
running session.

Two limits on that:

- Don't reload the Wayland protocol systems. The running window manager holds
  live objects from them.
- Some changes, such as a struct gaining a slot, can't be loaded into a
  running image. Restart for those. As your session's window manager, orrery
  restarts with your windows where they were.

Once something works, put it in `~/.config/orrery/init.lisp` to keep it.

## Tag the windows you start

`spawn` can tag the window its command opens with attributes of your own:

```lisp
(orrery:spawn "foot" :attributes '(("project" . "acme")))
```

A script can then name that window by `KEY=VALUE`:

```sh
orrery focus-window 'project=acme'
```

Tagging is best effort: a window orrery doesn't recognise in time arrives as
usual, untagged. Exactly one window must match, or the command is refused, and
`=` is the only operator. See
[window attributes](docs/control-socket.md#attributes) for the designator and
[windows you spawn](docs/layout.md#windows-you-spawn) for spawn's keywords.

## Run a checkout as your session

To work on orrery's source and use it as your window manager, run river with the
checkout's session script as its init command: see
[from a checkout](docs/session.md#from-a-checkout).

You can get a very long way extending Orrery without patching the source code;
most new features begin life in my configuration before being eventually migrated
(as makes sense) into the interior. [My config](https://github.com/davidlee/nix-config/tree/main/.config/orrery)

## Documentation

| | |
|---|---|
| [Keys and bindings](docs/keys.md) | every default key, the modes, and how to bind your own |
| [Pointer](docs/pointer.md) | dragging windows to move, place, swap, tab or float them; clicks on bars |
| [Layout rules](docs/layout.md) | the built-in layouts, where new windows go, writing a rule |
| [Contexts](docs/contexts.md) | task-named workspaces, and windows that are in several |
| [Several displays](docs/outputs.md) | a layout on each display, moving between them, holding one, unplugging |
| [Projects](docs/projects.md) | declaring projects, contexts that belong to one, finding files, choosing your terminal and editor, and the list for other programs |
| [Style](docs/configuration.md) | gaps, borders, tab bars, colours |
| [Session](docs/session.md) | starting, restarting and logging out, the log, the ready hook, the init file, attaching Emacs |
| [Control socket and CLI](docs/control-socket.md) | scripting, pickers, the event stream, and adding commands |
| [Noctalia plugins](contrib/noctalia/README.md) | keyboard pickers over orrery's queries, with preview images, and key help |
| [Architecture](docs/architecture.md) | layers, threads, and a map of the source |

## AI Assistance

Orrery is written mostly by agents, and uses [Doctrine](https://github.com/davidlee/doctrine) to keep them on track.

If you want to work with the code, Doctrine is highly recommended.

## Development

```sh
just test         # unit tests, no compositor
just integration  # headless river with real foot windows; `stock` for unpatched river
just external EXE # the tests that launch orrery, against an installed executable
just lint         # full recompile; any warning in orrery's own code fails
just gate         # test, luau-test (the noctalia plugins' modules), packaging tests, lint
```

Start with [architecture](docs/architecture.md) for how the code is laid out.
For work that's mostly about how something looks or feels, see
[PROTOTYPE.md](PROTOTYPE.md). The release and its packages are described in
[packaging](packaging/README.md).

Work, decisions and specifications are tracked with
[Doctrine](https://github.com/davidlee/doctrine), under `.doctrine/`:

```sh
doctrine backlog list     # what's planned
doctrine adr list         # architectural decisions
doctrine knowledge list   # smaller decisions, evidence, open questions
```

## Licence

Orrery is free software under the [GNU General Public License](LICENCE-GPLv3.txt), version 3
or, at your option, any later version. The libraries in [vendor](vendor/README.md) are MIT-licensed.
The packages also hold the other Lisp libraries that orrery is built with, and install their licences.

## Specifications and decisions

<!-- BEGIN:readme-index -->
### Product Specifications

- [PRD-001 — orrery: a live-editable tiling window manager for river](.doctrine/spec/product/001/spec-001.md) — `draft`
- [PRD-002 — orrery glossary: defined terms](.doctrine/spec/product/002/spec-002.md) — `draft`
- [PRD-003 — Extending and integrating orrery](.doctrine/spec/product/003/spec-003.md) — `draft`

### Technical Specifications

- [SPEC-001 — orrery WM process](.doctrine/spec/tech/001/spec-001.md) — `draft`
- [SPEC-002 — Arrangement engine](.doctrine/spec/tech/002/spec-002.md) — `draft`
- [SPEC-003 — Contexts and the display](.doctrine/spec/tech/003/spec-003.md) — `draft`
- [SPEC-004 — Restart state](.doctrine/spec/tech/004/spec-004.md) — `draft`
- [SPEC-005 — Extension API](.doctrine/spec/tech/005/spec-005.md) — `draft`
- [SPEC-006 — Input: seats, focus and key bindings](.doctrine/spec/tech/006/spec-006.md) — `draft`
- [SPEC-007 — Orrery system context](.doctrine/spec/tech/007/spec-007.md) — `draft`
- [SPEC-008 — Shared project registry](.doctrine/spec/tech/008/spec-008.md) — `draft`
- [SPEC-009 — Noctalia plugins](.doctrine/spec/tech/009/spec-009.md) — `draft`
- [SPEC-010 — Chrome: what orrery draws](.doctrine/spec/tech/010/spec-010.md) — `draft`

### Request for Comments

- [RFC-001 — Entities, occurrences and projections: orrery as the spatial side of work](.doctrine/rfc/001/rfc-001.md) — `open`
- [RFC-002 — Navigation and manipulation ergonomics: the selection as a subject, the four axes, and what lands when](.doctrine/rfc/002/rfc-002.md) — `resolved`
- [RFC-003 — decouple context from presentation](.doctrine/rfc/003/rfc-003.md) — `open`
- [RFC-004 — Learning from XMonad: what is settled, what is missing, and what to interrogate](.doctrine/rfc/004/rfc-004.md) — `open`
- [RFC-005 — Patching river: how orrery relates to its compositor's source](.doctrine/rfc/005/rfc-005.md) — `resolved`
- [RFC-006 — Scrolling layout: programme of work for a decent scrolling layout](.doctrine/rfc/006/rfc-006.md) — `open`
- [RFC-007 — Pointer drags: move, swap, drop targets and feedback](.doctrine/rfc/007/rfc-007.md) — `resolved`
- [RFC-008 — Config into core: defaults, keymap and promotion programme](.doctrine/rfc/008/rfc-008.md) — `open`
- [RFC-009 — v1 programme: themes and current state of the scope:v1 backlog](.doctrine/rfc/009/rfc-009.md) — `open`
- [RFC-010 — resources, interaction and composition](.doctrine/rfc/010/rfc-010.md) — `open`
- [RFC-011 — Knowledge and policy: how independently owned facts, evidence, predicates and rules cooperate](.doctrine/rfc/011/rfc-011.md) — `open`
- [RFC-012 — Programmable participation: how outside actors observe, compose, extend and influence the environment](.doctrine/rfc/012/rfc-012.md) — `open`
- [RFC-013 — Correlation: how orrery knows which application object a window shows](.doctrine/rfc/013/rfc-013.md) — `resolved`

### Architecture Decision Records

- [ADR-001 — Common Lisp (SBCL) as a river window-management client](.doctrine/adr/001/adr-001.md) — `accepted`
- [ADR-002 — WM thread owns all state; other threads reach it via mailbox and manage_dirty](.doctrine/adr/002/adr-002.md) — `accepted`
- [ADR-003 — Layered source: pure decisions below, thin protocol appliers above](.doctrine/adr/003/adr-003.md) — `accepted`
- [ADR-004 — Layout state is a stored tree of containers with rules; geometry is derived into a published plan](.doctrine/adr/004/adr-004.md) — `accepted`
- [ADR-005 — Contexts × outputs: a layout per cell, windows attached to many cells](.doctrine/adr/005/adr-005.md) — `accepted`
- [ADR-006 — A command is a transaction over WM state](.doctrine/adr/006/adr-006.md) — `accepted`
<!-- END:readme-index -->
