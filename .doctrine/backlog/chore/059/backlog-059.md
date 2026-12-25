# CHR-059: Attribute keys written by integrations carry no asserter prefix: zmx, emacs and emacs-frame predate RFC-011's convention

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

RFC-011's position on provenance (its Q3, 2026-12-25; a position, not yet a
decision): the asserter of an attribute is its key's prefix, each asserter
writes only its own prefix, and a classifier ranks the prefixes
(`user/project` before `zmux/project`).

The keys written today predate that and have no prefix:

| Key | Written by | Read by |
|---|---|---|
| `zmx` | config, `attach-zmx-session` and `visit-zmx-session` (a spawn claim) | `zmx-window-sessions`, `go-to-tagged-window`, `bin/` scripts |
| `emacs` | config, `go-to-emacs-frame` | `visit-emacs-dired`, `context-emacs-windows` |
| `emacs-frame` | config and orrery.el (frame parameter `orrery-frame`) | `desktop-picker`, `orrery-dired.el` |

All live in `~/.config/orrery` and orrery.el, not in `src/`.

Do this only once the convention is a decision. Then: choose the prefixes
(these are launch tags, so the asserter is the launcher, not zmx or Emacs),
rename writers and readers together, and decide what happens to windows
tagged under the old keys in a running session.
