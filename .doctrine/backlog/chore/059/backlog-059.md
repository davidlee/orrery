# CHR-059: Attribute keys written by integrations carry no asserter prefix: zmx, emacs and emacs-frame predate RFC-011's convention

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

DEC-490 (2026-12-25, from RFC-011's Q3): the asserter of an attribute is its key's prefix, each asserter
writes only its own prefix, and a classifier ranks the prefixes
(`user/project` before `zmux/project`).

The keys written today predate that and have no prefix:

| Key | Written by | Read by |
|---|---|---|
| `zmx` | config, `attach-zmx-session` and `visit-zmx-session` (a spawn claim) | `zmx-window-sessions`, `go-to-tagged-window`, `bin/` scripts |
| `emacs` | config, `go-to-emacs-frame` | `visit-emacs-dired`, `context-emacs-windows` |
| `emacs-frame` | config and orrery.el (frame parameter `orrery-frame`) | `desktop-picker`, `orrery-dired.el` |

All live in `~/.config/orrery` and orrery.el, not in `src/`.

A key with no prefix is orrery's own under DEC-490, and these are the
config's. To do: choose the prefixes
(these are launch tags, so the asserter is the launcher, not zmx or Emacs),
rename writers and readers together, and decide what happens to windows
tagged under the old keys in a running session.

## Done, 2026-12-25

The prefix names the integration: the code that knows one owner (RFC-010's
charter), which here spans the config's launcher and the helper inside
Emacs that releases the role. The user chose this ("I meant A") over a
`launch/` prefix. The agent first misread a reply and renamed to `launch/…`;
that was redone the same day and nothing was loaded in between.

Note: `zmx/` (this integration, for zmx sessions) and `zmux/` (the zmux
program, zmux IMP-021) are different asserters with similar names.

| Was | Is |
|---|---|
| `zmx` | `zmx/session` |
| `emacs` | `emacs/role` |
| `emacs-frame` | `emacs/frame` |

Changed together:

- `~/.config/orrery`: `integrations.lisp`, `desktop.lisp`,
  `bin/orrery-dired.el`, `PROJECTS.md`;
- `~/dev/orrery.el`: `orrery.el` (`orrery--match`), `test.el`, `river.py`,
  `README.md`, `switch.md`.

Nothing in `src/` named these keys.

Checked: the config's Lisp files load with no warnings against the deployed
checkout in a plain SBCL; orrery.el's unit tests pass (9 of 9);
`orrery-dired.el` parses. Not checked: anything in a running session, and
`river.py`, which starts a nested WM.

To take effect in a running session, in this order:

1. Reload the config from SLY: `(load "~/.config/orrery/init.lisp")`.
2. In Emacs, reload `orrery.el` and
   `~/.config/orrery/bin/orrery-dired.el`. The dired helper is loaded once
   per Emacs (`featurep`), so the old one stays until reloaded.
3. Rename the keys on the windows already tagged. Records are kept across a
   restart, so the old keys do not go away by themselves:

```sh
orrery --json windows | jq -c '
  .[] | . as $w
  | [{zmx: "zmx/session", emacs: "emacs/role", "emacs-frame": "emacs/frame"}
     | to_entries[] | select($w.attributes[.key] != null)
     | {(.value): $w.attributes[.key], (.key): null}] | add
  | select(.) | {id: $w.id, patch: .}' |
while IFS= read -r row; do
  orrery set-window-attributes "@$(printf %s "$row" | jq -r .id)" \
    "$(printf %s "$row" | jq -c .patch)"
done
```

The script was not run. An Emacs frame also holds the token in its frame
parameter `orrery-frame`, which is unchanged.

Seen and left: `orrery-switch.el` reads a bare `project` attribute on a
*window*. Nothing writes one; under DEC-490 a bare key would be orrery's.

## Resolved, 2026-12-25

The user ran the three steps ("mkay done"). Read from the live session
afterwards: no window holds any of the old keys. No window held any
attribute at all at that moment, so the script had nothing to rename, and a
tagged window under the new keys has not been observed yet.
