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

River (0.5+) handles compositing and input. SBCL builds the lisp image which
decides policy through the `river-window-management-v1` protocol. NixOS is assumed
but not necessary.

Optional dependencies, each for one feature:

- noctalia: the keyboard pickers and the key help in `contrib/noctalia`, and the shell the default keymap drives
- grim, ImageMagick and jq: the pickers' preview images; jq is also needed by a checkout's `bin/orrery`, with socat
- fd and jq: finding a file of a project; wl-copy (wl-clipboard) to copy its path, xdg-open to open it

See [the noctalia plugins](contrib/noctalia/README.md) and [what the project features need](docs/projects.md#what-each-part-needs).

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

## Try it

Let's assume you're using Nix with flakes. The dev shell (`nix develop`, or direnv) brings
SBCL, the Lisp libraries, river and foot.

The safe way to look around is a nested river: a compositor in a window on
your existing desktop.

```sh
just nested    # prints the nested session's WAYLAND_DISPLAY
```

Then, from a Lisp REPL started in this directory (SLY, or plain `sbcl`):

```lisp
(asdf:load-system "orrery")
(orrery:start :display "wayland-1")   ; the name `just nested` printed
(orrery:spawn "foot")
(orrery:spawn "foot")
```

You now have two terminals, tiled. Some keys to get going, all with Super:

| key | does |
|---|---|
| Return | another terminal |
| arrows | move focus |
| Shift+arrows | move the window |
| w | cycle the layout |
| Page Down / Page Up | next / previous context |
| q | close the window |

The [key reference](docs/keys.md) has the rest. `(orrery:stop)` ends it.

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
[layout](docs/layout.md) shows how to write one. After editing orrery's own
source, `(asdf:load-system "orrery")` loads the changes into the running
session.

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

## Use it for real

Run river with orrery as its init command, in a loop:

```sh
river -c 'while true; do /path/to/orrery/scripts/session; sleep 1; done'
```

[Running orrery as your window manager](docs/session.md) covers the rest:
why the loop, attaching Emacs, the init file, what a restart preserves and
what happens to errors.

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
| [Projects](docs/projects.md) | declaring projects, contexts that belong to one, finding files, choosing your terminal and editor, and the list for other programs |
| [Style](docs/configuration.md) | gaps, borders, tab bars, colours |
| [Session](docs/session.md) | running as the session's window manager |
| [Control socket and CLI](docs/control-socket.md) | scripting, pickers, the event stream, and adding commands |
| [Noctalia plugins](contrib/noctalia/README.md) | keyboard pickers over orrery's queries, with preview images, and key help |
| [Architecture](docs/architecture.md) | layers, threads, and a map of the source |

## AI Assistance

Orrery is written mostly by agents, and uses [Doctrine](https://github.com/davidlee/doctrine) keep them on track.

If you want to work with the code, Doctrine is highly recommended.

## Development

```sh
just test         # unit tests, no compositor
just integration  # headless river with real foot windows; `stock` for unpatched river
just external EXE # the tests that launch orrery, against an installed executable
just lint         # full recompile; any warning in orrery's own code fails
just gate         # test, luau-test (the noctalia plugins' modules), lint
```

Start with [architecture](docs/architecture.md) for how the code is laid out.
For work that's mostly about how something looks or feels, see
[PROTOTYPE.md](PROTOTYPE.md).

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

### Request for Comments

- [RFC-001 — Entities, occurrences and projections: orrery as the spatial side of work](.doctrine/rfc/001/rfc-001.md) — `open`
- [RFC-002 — Navigation and manipulation ergonomics: the selection as a subject, the four axes, and what lands when](.doctrine/rfc/002/rfc-002.md) — `resolved`
- [RFC-003 — decouple context from presentation](.doctrine/rfc/003/rfc-003.md) — `open`
- [RFC-004 — Learning from XMonad: what is settled, what is missing, and what to interrogate](.doctrine/rfc/004/rfc-004.md) — `open`
- [RFC-005 — Patching river: how orrery relates to its compositor's source](.doctrine/rfc/005/rfc-005.md) — `resolved`
- [RFC-006 — Scrolling layout: programme of work for a decent scrolling layout](.doctrine/rfc/006/rfc-006.md) — `open`
- [RFC-007 — Pointer drags: move, swap, drop targets and feedback](.doctrine/rfc/007/rfc-007.md) — `resolved`
- [RFC-008 — Config into core: defaults, keymap and promotion programme](.doctrine/rfc/008/rfc-008.md) — `open`

### Architecture Decision Records

- [ADR-001 — Common Lisp (SBCL) as a river window-management client](.doctrine/adr/001/adr-001.md) — `accepted`
- [ADR-002 — WM thread owns all state; other threads reach it via mailbox and manage_dirty](.doctrine/adr/002/adr-002.md) — `accepted`
- [ADR-003 — Layered source: pure decisions below, thin protocol appliers above](.doctrine/adr/003/adr-003.md) — `accepted`
- [ADR-004 — Layout state is a stored tree of containers with rules; geometry is derived into a published plan](.doctrine/adr/004/adr-004.md) — `accepted`
- [ADR-005 — Contexts × outputs: a layout per cell, windows attached to many cells](.doctrine/adr/005/adr-005.md) — `accepted`
<!-- END:readme-index -->
